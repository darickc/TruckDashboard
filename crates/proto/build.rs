//! Generates Rust types from shared/proto. Requires `protoc` on PATH
//! (`brew install protobuf` / `apt install protobuf-compiler`).

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let root = "../../shared/proto";
    let files = [
        "f250/vehicle/v1/vehicle.proto",
        "f250/vehicle/v1/diagnostics.proto",
        "f250/camera/v1/camera.proto",
        "f250/power/v1/display.proto",
        "f250/power/v1/switch.proto",
        "f250/nav/v1/position.proto",
        "f250/nav/v1/route.proto",
        "f250/nav/v1/search.proto",
        "f250/nav/v1/places.proto",
        "f250/nav/v1/online_map.proto",
        "f250/export/v1/export.proto",
        "f250/audio/v1/audio.proto",
        "f250/network/v1/wifi.proto",
        "f250/tpms/v1/tpms.proto",
    ];
    for f in files {
        println!("cargo:rerun-if-changed={root}/{f}");
    }
    let paths: Vec<String> = files.iter().map(|f| format!("{root}/{f}")).collect();
    tonic_prost_build::configure().compile_protos(&paths, &[root.to_string()])?;
    Ok(())
}
