# Golden Engine performance profile

Measured 2026-11-28 by golden/tests/profile-linux.sh on 4 CPU threads, 15 GB RAM, software OpenGL (llvmpipe (LLVM 20.1.2, 256 bits)). Window 1280x720.
A real GPU will draw faster; use these numbers to compare versions, not as PC performance.

| What | Result |
|---|---|
| Start to title screen | 6.18 s |
| Main menu | 60 FPS, 16.7 ms/frame (worst 16.7), RAM 788 MB, GC heap 311 MB |
| Main menu, Golden look (0.3.0-rc1: rain, leaves, butterflies, turning gear; menu-audit-linux.sh) | average 57.9 FPS over 579 samples, 95% of samples >= 55 FPS; RAM 812 MB on the first menu, 1060 MB plateau after visiting every screen (flat over 3 rounds: no leak) |
| Main menu intro | 1.36 s from the title screen, ~0.8 s when coming back |
| Editors hub first frame | ~950 ms (card pictures uploaded on software OpenGL); input is accepted after it |
| Editors hub | 60 FPS, 16.7 ms/frame (worst 16.7), RAM 883 MB, GC heap 362 MB |
| Stage Editor | open 1.06 s; 60 FPS, 16.7 ms/frame (worst 16.9), RAM 878 MB, GC heap 266 MB |
| Animation Studio | open 1.06 s; 57 FPS, 17.5 ms/frame (worst 23.1), RAM 852 MB, GC heap 271 MB |
| Event System | open 1.05 s; 60 FPS, 16.7 ms/frame (worst 17.2), RAM 911 MB, GC heap 268 MB |
| Character Editor | open 1.05 s; 60 FPS, 16.8 ms/frame (worst 17.3), RAM 984 MB, GC heap 256 MB |
| Bot Preview: click to song start (Bopeebo) | 4.35 s |
| Gameplay (Bopeebo, bot) | 60 FPS, 16.7 ms/frame (worst 16.7), RAM 1135 MB, GC heap 288 MB |

Re-run: `golden/tests/profile-linux.sh` (needs a Linux build). The FPS / memory figures come from the in-game performance monitor (Developer Mode), which can also be shown on screen in Options > Golden Engine.
