# Architecture

The current architecture reference is [Legacy Core Architecture Panorama](LEGACY_CORE_ARCHITECTURE.md).

Use that document as the shared map for SDK migration work. It describes how the application and service tools (`vic_cbdam_viewer`, `vic_ratman_nav3d`, terrain/texture builders, Apache modules) depend on Ratman scene/VFS libraries, CBDAM/Geo domain libraries, and the `sl` foundation library.

For implementation decisions:

- Treat `libvic_cbdam_base` as the primary SDK extraction target.
- Keep Qt/OpenGL viewer code and nav3d product UI outside the core SDK.
- Keep builders and Apache modules as downstream validation clients until data format compatibility is stable.
- Use the viewer baseline as the first regression guard for core changes.
