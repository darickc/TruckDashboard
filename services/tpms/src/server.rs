//! `f250.tpms.v1.TpmsService` (ADR-0057).

use std::path::Path;
use std::pin::Pin;
use std::sync::Arc;

use f250_proto::tpms::v1 as pb;
use pb::tpms_service_server::{TpmsService, TpmsServiceServer};
use tokio::sync::watch;
use tokio_stream::{Stream, StreamExt, wrappers::WatchStream};
use tonic::{Request, Response, Status};

use crate::convert::from_pb;
use crate::core::Core;

#[derive(Clone)]
pub struct Api {
    core: Arc<Core>,
    status: watch::Receiver<pb::TpmsStatus>,
}

impl Api {
    pub fn new(core: Arc<Core>, status: watch::Receiver<pb::TpmsStatus>) -> Self {
        Api { core, status }
    }
}

type TpmsStream = Pin<Box<dyn Stream<Item = Result<pb::WatchTpmsResponse, Status>> + Send>>;

#[tonic::async_trait]
impl TpmsService for Api {
    type WatchTpmsStream = TpmsStream;

    async fn watch_tpms(
        &self,
        _: Request<pb::WatchTpmsRequest>,
    ) -> Result<Response<Self::WatchTpmsStream>, Status> {
        let s = WatchStream::new(self.status.clone()).map(|status| {
            Ok(pb::WatchTpmsResponse {
                status: Some(status),
            })
        });
        Ok(Response::new(Box::pin(s)))
    }

    async fn bind_sensor(
        &self,
        req: Request<pb::BindSensorRequest>,
    ) -> Result<Response<pb::BindSensorResponse>, Status> {
        let r = req.into_inner();
        let p = pb::Position::try_from(r.position)
            .ok()
            .and_then(from_pb)
            .ok_or_else(|| Status::invalid_argument("which wheel?"))?;
        self.core
            .bind(p, &r.sensor_id)
            .map_err(|e| Status::internal(format!("saving the bindings: {e}")))?;
        Ok(Response::new(pb::BindSensorResponse {}))
    }

    async fn set_trailer_hitched(
        &self,
        req: Request<pb::SetTrailerHitchedRequest>,
    ) -> Result<Response<pb::SetTrailerHitchedResponse>, Status> {
        self.core
            .set_trailer_hitched(req.into_inner().hitched)
            .map_err(|e| Status::internal(format!("saving the trailer switch: {e}")))?;
        Ok(Response::new(pb::SetTrailerHitchedResponse {}))
    }
}

/// Serves on `unix:PATH` or `tcp:HOST:PORT` until the server fails.
pub async fn serve(listen: &str, api: Api) -> Result<(), String> {
    let router = tonic::transport::Server::builder().add_service(TpmsServiceServer::new(api));
    if let Some(path) = listen.strip_prefix("unix:") {
        let path = Path::new(path);
        if let Some(dir) = path.parent() {
            std::fs::create_dir_all(dir).map_err(|e| e.to_string())?;
        }
        let _ = std::fs::remove_file(path); // stale socket from a previous run
        let listener = tokio::net::UnixListener::bind(path).map_err(|e| e.to_string())?;
        eprintln!("[tpms] API on unix:{}", path.display());
        router
            .serve_with_incoming(tokio_stream::wrappers::UnixListenerStream::new(listener))
            .await
            .map_err(|e| e.to_string())
    } else if let Some(addr) = listen.strip_prefix("tcp:") {
        let addr: std::net::SocketAddr = addr.parse().map_err(|e| format!("{e}"))?;
        eprintln!("[tpms] API on tcp:{addr}");
        router.serve(addr).await.map_err(|e| e.to_string())
    } else {
        Err("must start with unix: or tcp:".to_string())
    }
}
