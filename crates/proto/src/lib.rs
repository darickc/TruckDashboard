//! Generated gRPC types for the head-unit API. The `.proto` files in
//! `shared/proto/` are the source of truth; nothing here is hand-written.

#![allow(clippy::all, clippy::pedantic, missing_docs)]

pub mod vehicle {
    pub mod v1 {
        tonic::include_proto!("f250.vehicle.v1");
    }
}

pub mod camera {
    pub mod v1 {
        tonic::include_proto!("f250.camera.v1");
    }
}

pub mod power {
    pub mod v1 {
        tonic::include_proto!("f250.power.v1");
    }
}

pub mod nav {
    pub mod v1 {
        tonic::include_proto!("f250.nav.v1");
    }
}

pub mod export {
    pub mod v1 {
        tonic::include_proto!("f250.export.v1");
    }
}

pub mod audio {
    pub mod v1 {
        tonic::include_proto!("f250.audio.v1");
    }
}

pub mod network {
    pub mod v1 {
        tonic::include_proto!("f250.network.v1");
    }
}

pub mod tpms {
    pub mod v1 {
        tonic::include_proto!("f250.tpms.v1");
    }
}
