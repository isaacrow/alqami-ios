# Apple's 3D and AR kits in Alqami

Which kit is used where. The ones marked "new" were added in this round. The last section lists the ones that can't go in an iPhone app, and why.

## 1. Core AR and spatial

| Kit | Where in Alqami |
|---|---|
| ARKit world tracking, planes, LiDAR mesh | Every AR screen (Lens, Hold/throw/break, Measure, Map on the table, Portal, Virtual museum…) |
| ARKit image and object detection | Museum Lens (manuscript pages, scanned objects) |
| ARKit body tracking | Pose game |
| ARKit face tracking | **new** Try it on |
| ARKit hand tracking (Vision hand pose) | Hold/throw/break, Virtual museum, Particle morph |
| ARKit geo tracking (ARGeoTrackingConfiguration, ARGeoAnchor) | Iraq around you |
| ARKit world maps | Notes in the room, Shared AR |
| RealityKit physics and collisions | Hold/throw/break (gravity, throwing, breaking, stacking) |
| RealityKit particles | Snow globe, **new** sand on the wind in the Portal |
| RealityKit portals (WorldComponent, PortalComponent) | **new** A door into the past |
| RealityKit custom meshes (MeshDescriptor, LowLevelMesh) | Particle morph, Memories relief, **new** Portal dunes |
| RealityKit Gaussian splats and Metal shaders | Memories (splat renderer kept; relief mesh used on photos) |
| RealityKit spatial audio | Virtual museum, life-size view |
| RoomPlan | The hall's digital twin |
| Object Capture (PhotogrammetrySession, ObjectCaptureSession) | Studio |
| SwiftUI 3D (RealityView, rotate and magnify gestures) | 3D viewer, Hold/throw/break |
| AR Quick Look | Life-size view, "Open in Quick Look" |
| Spatial (Point3D) | **new** Measure's lengths |

## 2. GPU and shading

| Kit | Where |
|---|---|
| Metal and the Metal Shading Language | Memories splat shaders, character busts |
| Core Image on the GPU | Lens crops, glare masks, depth maps |

## 3. 3D files

| Kit | Where |
|---|---|
| USDZ | All collection and monument models |
| Model I/O | LiDAR mesh scan export (Studio), **new** PHASE sound shape in the Portal |
| Image I/O | Depth maps, saving photos |

## 4. Vision, depth and motion

| Kit | Where |
|---|---|
| Vision | Feature prints (Lens fallback), hand and body pose, text (Read an inscription) |
| Core ML | DINOv2 recogniser, Depth Anything V2 |
| AVFoundation depth (AVDepthData) | Memories (depth from portrait photos) |
| Core Motion | Snow globe (shake it), **new** barometric altitude in Iraq around you |

## 5. Sound and touch

| Kit | Where |
|---|---|
| PHASE | **new** the desert wind heard from the Portal's doorway, with distance and reverb |
| AVAudioEngine with AVAudioEnvironmentNode (HRTF) | **new** pings from each place's real direction in Iraq around you |
| Core Haptics | Touch to feel, **new** the Portal's thud and hum |

## 6. Location and people together

| Kit | Where |
|---|---|
| Core Location | Iraq around you, at-the-site AR, arrival notices |
| MapKit | **new** Map on the table (satellite snapshot of Iraq), monument maps |
| Nearby Interaction (UWB) | **new** Find your companion, with ARKit camera assistance |
| Multipeer Connectivity | Shared AR, **new** Find your companion's token exchange |
| GroupActivities (SharePlay) | **new** view an object together on FaceTime (the button on each object's page) |

## 7. Games

| Kit | Where |
|---|---|
| SpriteKit | **new** the radar in Iraq around you |
| GameplayKit | **new** Perlin-noise dunes in the Portal |
| GameController | **new** turn and zoom the 3D viewer with a PlayStation, Xbox or MFi controller |
| Core Animation | All UI (SwiftUI 3D effects are built on it) |

## Not in the app, and why

- **CompositorServices and ImmersiveSpace**: these run only on Apple Vision Pro (visionOS), not on iPhone.
- **SceneKit, GLKit, OpenGL ES**: Apple has deprecated them. RealityKit and Metal do the same jobs and are already in the app.
- **MaterialX and Shader Graph**: you author these in Reality Composer Pro on a Mac and ship them in a `.reality` file. There's no Mac in this setup, so the app's materials are written in code instead.
- **Metal Performance Shaders and MetalKit**: nothing in the app needs them yet. Core ML and Core Image already run their work on the GPU.
- **Reality Composer, Reality Composer Pro, Reality Converter, USDZ tools, the Metal debugger, the visionOS Simulator**: these are Mac apps and tools for making things, not parts of an app. The CI pipeline already converts models to USDZ.
