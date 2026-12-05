# Precompiled domain plugin

The Unity runtime references `Wandao.Domain.dll`, built from `src/Wandao.Domain` for `.NET Standard 2.1`.

For local Editor use, download the `Wandao.Domain-netstandard2.1` artifact from the latest successful **Unity Domain CI** run and place `Wandao.Domain.dll` in this folder.

The Android GitHub Actions workflow builds the same assembly from source and copies it here before Unity imports the project. Do not commit an arbitrary or stale DLL; the artifact must match the branch's source.
