# FCL-derived input core

GPL-3.0-only derived input methods, source: https://github.com/FCL-Team/FoldCraftLauncher/tree/0f94228eb3167dfe179c9ac8dbb094666a548f72. Copyright and attribution belong to FCL-Team and its contributors; original files ControlButton.java, ControlDirection.java and TouchPad.java. The original source is retrieved at the pinned revision, not rewritten or imitated. generate.py adapts the method interfaces to the Cheems GLFW bridge. The generated implementation is included in the test archive alongside the upstream GPL license. The complete integration source and build recipe are in https://github.com/Cheems-gta/Cheems-Launcher/tree/runtime-preview (exact build revision in build.txt). The pinned Amethyst runtime source remains subject to its original license. Distribution of the combined GPL-derived runtime must comply with GPL-3.0 and provide corresponding source, build instructions and original notices.

Scope: upstream eight-direction selection, key-list press/release output, direct click scheduling. Cheems still provides the Android View, layout importer, drawing, multi-pointer ownership, coordinate scaling, key reference counting, and lifecycle release. The full FCL editor, button styles, group management, long-press/toggle events, and SDL bridge are not yet migrated. This is not a full FCL control subsystem replacement. Existing auth, Java and launcher UI unchanged.

Reproduce extraction: checkout the pinned revision, run python3 runtime/fcl_input_core/generate.py <checkout> runtime/fcl_input_core/generated/FclInputCore.java. CI compiles and exercises the extracted core, then existing real JVM callback tests. ARM64 physical-device input remains a separate acceptance step.

Stage 2: ordinary press-event key lists are now imported and dispatched as bounded chords through the upstream-derived KeyOutput. The existing editor accepts CTRL+Q etc.; single-key layouts remain compatible. Toggle, repeat, full event schema, native FCL views, and grouping remain pending.

Stage 3: FclButtonStyle.java is generated from the actual upstream ControlButton.refreshStyle drawable setters and default controller by Tungsten. Normal and pressed ARGB colors, stroke/radius (tenths of dp), and text size (sp) are retained from named FCL buttonStyles. The Android renderer still uses the Cheems overlay and Flutter editor preview; full FCL native view, style editor, and directional style import are pending. Generated file included in candidate source archive.

Stage 4: adapt the pinned ControlButton.refreshBaseInfo and BaseInfoData independent width/height and remaining-space positioning semantics. Imported dimensions are normalized to the import screen; the Cheems preview and native overlay use rectangular bounds for both rendering and input. Original dp/reference behavior across screen changes and full native FCL views remain pending.

Stage 5: adapt pinned ControlDirection.getSize/refreshBaseInfo for one visible standard WASD direction layout. The normalized square width-derived size and center drive the existing circular overlay, with draggable/scalable Flutter preview. Full direction view, style, follow mode, sneak and arbitrary direction key lists remain pending.

Stage 6: extract actual FCL ControlDirection ROCKER drawable setters and size/corner equations, and preserve nine named rocker style fields in the editor and Android overlay. The circular hit region and existing direction bridge remain; native BUTTON view, follow/lock and group behavior are pending.

Stage 7: adapt FCL ControlViewGroup, BaseInfoData visibility and ControlButton.handleTickEvent group binding semantics for ordinary press events, including group-only buttons. Runtime visibility gates drawing and hit tests, releases hidden inputs, and resets on layout load. Full group editor and other event types remain pending.

Stage 8: adapt FCL group editing operations to Flutter (create group with selected member, move, rename, initial visibility, per-control visibility, edit press group bindings and add a group-only switch). Empty groups are not independently stored. This is not a port of the entire Android editor.
