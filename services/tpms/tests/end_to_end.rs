//! The tpms service with simulated sensors (ADR-0057): the status over its
//! unix socket, binding and the trailer switch saved, and the scenarios'
//! alerts on a paused clock. [SIM]: no radio is involved.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::sync::Arc;
use std::time::Duration;

use f250_proto::tpms::v1 as pb;
use hyper_util::rt::TokioIo;
use pb::tpms_service_client::TpmsServiceClient;
use tokio::sync::{mpsc, watch};
use tonic::transport::{Channel, Endpoint, Uri};
use tpms_core::{Bindings, Limits};
use tpms_service::core::{Core, Setup, load_bindings, pump};
use tpms_service::server::{self, Api};
use tpms_service::{Radio, sim};

fn dir(test: &str) -> std::path::PathBuf {
    let d = std::env::temp_dir().join(format!("f250-tpms-{test}-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&d);
    std::fs::create_dir_all(&d).expect("temp dir");
    d
}

fn start(
    scenario: &str,
    state: Option<std::path::PathBuf>,
) -> (Arc<Core>, watch::Receiver<pb::TpmsStatus>) {
    let (core, status) = Core::new(Setup {
        limits: Limits::default(),
        example_limits: true,
        state_file: state,
        bindings: sim::bindings(),
        simulated: true,
        adapter: String::new(),
    });
    let core = Arc::new(core);
    let (tx, rx) = mpsc::channel(256);
    let (_radio_tx, radio_rx) = watch::channel(Radio::listening());
    tokio::spawn(sim::run(scenario.to_string(), tx));
    tokio::spawn(pump(core.clone(), rx, radio_rx, None));
    (core, status)
}

async fn client(path: &str) -> TpmsServiceClient<Channel> {
    let path = path.to_string();
    for _ in 0..100 {
        if std::path::Path::new(&path).exists() {
            break;
        }
        tokio::time::sleep(Duration::from_millis(20)).await;
    }
    let channel = Endpoint::from_static("http://localhost")
        .connect_with_connector(tower::service_fn(move |_: Uri| {
            let path = path.clone();
            async move {
                tokio::net::UnixStream::connect(path)
                    .await
                    .map(TokioIo::new)
            }
        }))
        .await
        .expect("connect");
    TpmsServiceClient::new(channel)
}

async fn next_status(
    stream: &mut tonic::Streaming<pb::WatchTpmsResponse>,
    want: impl Fn(&pb::TpmsStatus) -> bool,
) -> pb::TpmsStatus {
    tokio::time::timeout(Duration::from_secs(15), async {
        loop {
            let s = stream.message().await.unwrap().unwrap().status.unwrap();
            if want(&s) {
                return s;
            }
        }
    })
    .await
    .expect("the status never came")
}

fn tyre(s: &pb::TpmsStatus, p: pb::Position) -> &pb::Tyre {
    s.tyres
        .iter()
        .find(|t| t.position == p as i32)
        .expect("every position is listed")
}

#[tokio::test]
async fn status_binding_and_trailer_over_the_socket() {
    let d = dir("socket");
    let state = d.join("state.json");
    let (core, status) = start("normal", Some(state.clone()));
    let path = d.join("tpms.sock").display().to_string();
    let listen = format!("unix:{path}");
    tokio::spawn(async move { server::serve(&listen, Api::new(core, status)).await });
    let mut c = client(&path).await;
    let mut stream = c
        .watch_tpms(pb::WatchTpmsRequest {})
        .await
        .unwrap()
        .into_inner();

    let s = next_status(&mut stream, |s| {
        s.tyres
            .iter()
            .filter(|t| t.state == pb::TyreState::Ok as i32)
            .count()
            == 8
            && !s.unsupported.is_empty()
    })
    .await;
    assert!(s.available && s.simulated && s.example_limits && s.trailer_hitched);
    let lf = tyre(&s, pb::Position::TruckLf);
    let r = lf.reading.as_ref().unwrap();
    assert!((r.pressure_kpa / 6.894_757 - 60.0).abs() < 0.5);
    assert_eq!(r.family, "ITPMS (K)");
    assert_eq!(r.provenance, pb::Provenance::ImportedUnverified as i32);
    assert_eq!(
        tyre(&s, pb::Position::TruckSpare).state,
        pb::TyreState::NoSensor as i32
    );
    assert!(s.alerts.is_empty(), "{:?}", s.alerts);
    let s = next_status(&mut stream, |s| !s.heard.is_empty()).await;
    assert_eq!(s.heard[0].sensor_id, "30:5D:BE:00:00:09");
    assert_eq!(s.heard[0].label, "305DBE");

    // The unbound sensor onto the spare; it leaves the heard list.
    c.bind_sensor(pb::BindSensorRequest {
        position: pb::Position::TruckSpare as i32,
        sensor_id: "30:5D:BE:00:00:09".into(),
    })
    .await
    .unwrap();
    let s = next_status(&mut stream, |s| {
        tyre(s, pb::Position::TruckSpare).sensor_id == "30:5D:BE:00:00:09"
    })
    .await;
    assert!(s.heard.is_empty());

    c.set_trailer_hitched(pb::SetTrailerHitchedRequest { hitched: false })
        .await
        .unwrap();
    next_status(&mut stream, |s| !s.trailer_hitched).await;

    let err = c
        .bind_sensor(pb::BindSensorRequest {
            position: pb::Position::Unspecified as i32,
            sensor_id: "x".into(),
        })
        .await
        .unwrap_err();
    assert_eq!(err.code(), tonic::Code::InvalidArgument);

    let saved: Bindings = load_bindings(&state).unwrap().unwrap();
    assert!(!saved.trailer_hitched);
    assert_eq!(
        saved.sensor(tpms_core::Position::TruckSpare),
        Some("30:5D:BE:00:00:09")
    );
}

#[tokio::test(start_paused = true)]
async fn fast_leak_scenario_alerts_on_the_right_rear() {
    let (_core, status) = start("fast_leak", None);
    tokio::time::sleep(Duration::from_secs(150)).await;
    let s = status.borrow().clone();
    let rr = tyre(&s, pb::Position::TruckRr);
    assert_eq!(rr.state, pb::TyreState::FastLeak as i32, "{rr:?}");
    let a = &s.alerts[0];
    assert_eq!(a.kind, pb::AlertKind::FastLeak as i32);
    assert_eq!(a.level, pb::AlertLevel::Critical as i32);
    assert_eq!(a.position, pb::Position::TruckRr as i32);
    assert!(a.rate_kpa_per_min / 6.894_757 > 3.0, "{a:?}");
}

#[tokio::test(start_paused = true)]
async fn a_quiet_sensor_goes_stale_with_its_last_value() {
    let (_core, status) = start("quiet_sensor", None);
    tokio::time::sleep(Duration::from_secs(16 * 60 + 5)).await;
    let s = status.borrow().clone();
    let fl = tyre(&s, pb::Position::TrailerFl);
    assert_eq!(fl.state, pb::TyreState::Stale as i32);
    let r = fl.reading.as_ref().unwrap();
    assert!(r.age_ms >= 15 * 60 * 1000);
    assert!((r.pressure_kpa / 6.894_757 - 50.0).abs() < 0.5);
    assert!(
        s.alerts
            .iter()
            .any(|a| a.kind == pb::AlertKind::NotHeard as i32
                && a.position == pb::Position::TrailerFl as i32)
    );
    // The others keep reporting.
    assert_eq!(
        tyre(&s, pb::Position::TrailerFr).state,
        pb::TyreState::Ok as i32
    );
}

#[tokio::test(start_paused = true)]
async fn slow_leak_goes_low_without_a_fast_leak() {
    let (_core, status) = start("slow_leak", None);
    tokio::time::sleep(Duration::from_secs(14 * 60)).await;
    let s = status.borrow().clone();
    let rr = tyre(&s, pb::Position::TrailerRr);
    assert_eq!(rr.state, pb::TyreState::Low as i32, "{rr:?}");
    assert!(
        !s.alerts
            .iter()
            .any(|a| a.kind == pb::AlertKind::FastLeak as i32)
    );
}
