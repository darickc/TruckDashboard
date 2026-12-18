//! `tpms`: tyre pressure from Bluetooth sensors, as `f250.tpms.v1`
//! (ADR-0057). It only listens: it never pairs, connects or writes.
//!
//!   tpms --listen unix:/run/f250-tpms/tpms.sock --adapter hci1 \
//!        --state /var/lib/f250/tpms/state.json --limits /etc/f250/tpms-limits.json
//!   tpms --listen unix:/tmp/f250/tpms.sock --simulate [normal|slow_leak|fast_leak|quiet_sensor]

use std::path::PathBuf;
use std::process::ExitCode;
use std::sync::Arc;

use clap::Parser;
use f250_sd_notify::{Heartbeat, Notifier, run_watchdog};
use tokio::sync::{mpsc, watch};
use tpms_service::core::{Core, Setup, load_bindings, load_limits, pump};
use tpms_service::server::{self, Api};
use tpms_service::{Radio, bluez, sim};

#[derive(Parser)]
#[command(about = "F-250 tyre pressure from Bluetooth sensors (f250.tpms.v1); listens only")]
struct Args {
    /// The API: unix:PATH or tcp:HOST:PORT.
    #[arg(long, value_name = "ENDPOINT")]
    listen: String,
    /// The Bluetooth adapter to listen on. hci1: a USB adapter of its own
    /// (ADR-0057 decision 4).
    #[arg(long, default_value = "hci1")]
    adapter: String,
    /// Where the wheel bindings and the trailer switch are saved.
    #[arg(long, value_name = "FILE")]
    state: Option<PathBuf>,
    /// The owner's limits (JSON). Missing: the built-in examples, and the
    /// screen says so.
    #[arg(long, value_name = "FILE")]
    limits: Option<PathBuf>,
    /// Made-up sensors instead of the radio, labelled simulated:
    /// normal, slow_leak, fast_leak or quiet_sensor.
    #[arg(long, value_name = "SCENARIO", num_args = 0..=1, default_missing_value = "normal")]
    simulate: Option<String>,
}

#[tokio::main(flavor = "current_thread")]
async fn main() -> ExitCode {
    let args = Args::parse();
    if let Some(s) = &args.simulate
        && !sim::SCENARIOS.contains(&s.as_str())
    {
        eprintln!(
            "[tpms] --simulate: {s}? one of {}",
            sim::SCENARIOS.join(", ")
        );
        return ExitCode::FAILURE;
    }
    let state = args.state.clone().unwrap_or_else(|| {
        PathBuf::from(if args.simulate.is_some() {
            "/tmp/f250/tpms/state.json"
        } else {
            "/var/lib/f250/tpms/state.json"
        })
    });
    let (limits, example_limits) = match load_limits(args.limits.as_deref()) {
        Ok(l) => l,
        Err(e) => {
            // A broken limits file is the owner's to fix; the examples
            // would hide that their limits aren't in force.
            eprintln!("[tpms] limits: {e}");
            return ExitCode::FAILURE;
        }
    };
    if example_limits {
        eprintln!(
            "[tpms] example limits: no limits file, or one that doesn't set every axle's target (not the placard)"
        );
    }
    let bindings = match load_bindings(&state) {
        Ok(Some(b)) => b,
        Ok(None) if args.simulate.is_some() => sim::bindings(),
        Ok(None) => Default::default(),
        Err(e) => {
            eprintln!("[tpms] bindings unreadable, starting with none: {e}");
            Default::default()
        }
    };

    let notifier = Notifier::from_env();
    if let Some(problem) = notifier.problem() {
        eprintln!("[tpms] {problem}");
    }
    let heartbeat = Heartbeat::new();
    tokio::spawn(run_watchdog(notifier.clone(), heartbeat.clone(), "tpms"));

    let (core, status) = Core::new(Setup {
        limits,
        example_limits,
        state_file: Some(state),
        bindings,
        simulated: args.simulate.is_some(),
        adapter: if args.simulate.is_some() {
            String::new()
        } else {
            args.adapter.clone()
        },
    });
    let core = Arc::new(core);
    let (tx, rx) = mpsc::channel(256);
    let (radio_tx, radio_rx) = watch::channel(Radio::unavailable("starting"));
    let what = match &args.simulate {
        Some(scenario) => {
            radio_tx.send_replace(Radio::listening());
            tokio::spawn(sim::run(scenario.clone(), tx));
            format!("simulated sensors ({scenario})")
        }
        None => {
            tokio::spawn(bluez::run(args.adapter.clone(), tx, radio_tx.clone()));
            format!("Bluetooth {}", args.adapter)
        }
    };
    tokio::spawn(pump(core.clone(), rx, radio_rx, Some(heartbeat)));
    let listen = args.listen.clone();
    let serving = tokio::spawn(async move { server::serve(&listen, Api::new(core, status)).await });
    eprintln!("[tpms] tyres from {what}");
    if let Err(e) = notifier.ready(&format!("tyres from {what}")) {
        eprintln!("[tpms] systemd READY not sent: {e}");
    }
    let mut term = match tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate()) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("[tpms] can't watch SIGTERM: {e}");
            return ExitCode::FAILURE;
        }
    };
    let code = tokio::select! {
        _ = term.recv() => ExitCode::SUCCESS,
        _ = tokio::signal::ctrl_c() => ExitCode::SUCCESS,
        r = serving => {
            match r {
                Ok(Err(e)) => eprintln!("[tpms] API on {}: {e}", args.listen),
                Ok(Ok(())) => eprintln!("[tpms] API on {} stopped", args.listen),
                Err(e) => eprintln!("[tpms] API task: {e}"),
            }
            ExitCode::FAILURE
        }
    };
    drop(radio_tx);
    let _ = notifier.stopping();
    code
}
