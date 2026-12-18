# Pre-Publish Audit Report — Category 4: All 6 Plots (`Plot_1..Plot_6`) & 6 Gang Mouths

**Auditor:** `audit-plots`  
**Mode:** Disk-Only Audit & Idempotent Studio World Repair (`0` Studio MCP calls, `0` edits to `src/`)  
**World Repair Script:** `tools/prepublish_audit/fix_04_plots_and_gangs.luau`  
**Inspected Sources:**
- `tools/prepublish_audit/world_telemetry.json` & `tools/prepublish_audit/00_harvest_p4_props_npcs_plots.luau`
- `docs/screenshots/audit_before/cat4_plots_1_2.png`, `cat4_plots_3_4.png`, `cat4_plots_5_6.png` (+ cross-angle references `cat1_gang_panorama_warga.png`, `fase2_4_depan_plot.png`, `fase2_5_dalam_plot.png`, `m2_2_expanded_wing_kasir.png`, `m4_1_seasonal_event_hud.png`, `m4_3_six_plots_active_kampung.png`, `m4_4_vip_loket_boost_combo.png`, `m4_qa_cashier_pov_counter1.png`)
- `tools/fase2_swarm/build_mega_kampung_02_roads_alun2.luau`, `tools/fase2_swarm/build_mega_kampung_03_plots.luau`, `tools/fase2_swarm/build_mega_kampung_07_polish.luau`
- `tools/stage0_polish/01_yards_and_culverts.luau`, `tools/stage0_polish/03_plot_anchors_and_prefabs.luau`, `tools/stage0_polish/03c_fix_status_sign.luau`
- `src/server/PlotService.luau`, `src/client/CustomerVisualController.luau`, `src/client/InteractionController.luau`

---

## 1. Executive Summary of Plots & Gang Mouths

| Plot | Gang Name | Center `(X, Y, Z)` | Yaw / LookVector | Nearest Portal (Before -> After) | Confirmed Issues Found & Repaired |
|---|---|---|---|---|---|
| `Plot_1` | `Gg. Masjid` | `(-62, 0.22, 190)` | `0°` / `(0, 0, -1)` | `PortalGang_GgMasjid` (`56.2m` -> `56.2m`) | 3m grass trench at gang mouth; `QueueNode_07` inside `MotorWargaParkir1` (`0.60m`); `SepedaTerasLoket` crashed into waiting chairs/bin; floating `StatusSign` bracket; missing `SignAnchor`; Wing 1->2 sightline blocked; Wing 2 missing left wall; `Wing1_ChairSeat` impaling `Counter_2.EmployeeSpot`; back-wall shelf clipping calendar/poster. |
| `Plot_2` | `Gg. Kenanga` | `(62, 0.22, 190)` | `0°` / `(0, 0, -1)` | `PortalGang_GgKenanga` (`56.2m` -> `56.2m`) | Same plot-template defects + hardcoded **green** `SurfaceGui.Background` on `sign_0..3` overriding blue `AccentColor` `(32, 108, 178)` in Play mode; `StatusSign` visually overlapping `PapanDepanKasir` from boulevard approach (`cat4_plots_1_2.png`). |
| `Plot_3` | `Gg. Sawah` | `(136, 0.22, 0)` | `-90°` / `(+1, 0, 0)` | `PortalGang_GgSawah` on `Gang_Sawah_N` (`76.9m` -> **`51.2m`** via `PortalGang_GgSawah_MidU/S`) | **Zero `PortalGang` arch on `Gang_Sawah_Mid`** (both `Z=±43` mouths unmarked!); 1m grass trenches at all 4 `Gg. Sawah` mouths; **3.0-stud plot-to-gang setback** (vs `2.0m` on `Plot_1/2/4/5`) leaving `JembatanMasukKavling` grazing cobble by `0.2m` + bare grass verge & missing west mid-gang selokan; green `SurfaceGui` overriding red accent `(184, 62, 46)`; plus all shared template defects. |
| `Plot_4` | `Gg. Mawar` | `(62, 0.22, -190)` | `180°` / `(0, 0, +1)` | `PortalGang_GgMawar` (`56.2m` -> `56.2m`) | 3m grass trench at gang mouth; `MotorWargaParkir1` visibly clipping through potted palm & pillar (`cat1_gang_panorama_warga.png`); green `SurfaceGui` overriding gold accent `(198, 136, 22)`; plus all shared template defects. |
| `Plot_5` | `Gg. Cempaka` | `(-62, 0.22, -190)` | `180°` / `(0, 0, +1)` | `PortalGang_GgCempaka` (`56.2m` -> `56.2m`) | 3m grass trench at gang mouth; `PortalGang_GgCempaka` outward boulevard face showing inward subtitle; green `SurfaceGui` overriding orange accent `(196, 88, 28)`; plus all shared template defects. |
| `Plot_6` | `Gg. Melati` | `(-136, 0.22, 0)` | `+90°` / `(-1, 0, 0)` | `PortalGang_GgMelati` on `Gang_Melati_N` (`76.9m` -> **`51.2m`** via `PortalGang_GgMelati_MidU/S`) | **Zero `PortalGang` arch on `Gang_Melati_Mid`**; 1m grass trenches at all 4 `Gg. Melati` mouths; **3.0-stud plot-to-gang setback** (`X=-164` vs `-167`) + bare grass verge (`cat4_plots_5_6.png` bottom-right) & missing east mid-gang selokan; green `SurfaceGui` visibly clashing on purple ruko `(122, 58, 158)` (`m4_3_six_plots_active_kampung.png`); plus all shared template defects. |

---

## 2. Detailed Audit Findings & Root Causes

### Finding 4.1 — Bare Green Grass Trenches Across ALL Boulevard-to-Gang Mouths (`HIGH`)
- **Evidence (`world_telemetry.json` & `cat4_plots_1_2.png`, `cat4_plots_3_4.png`, `cat4_plots_5_6.png`):**
  - `JalanRaya_Utara` and `JalanRaya_Selatan` N-S asphalt spans `X = [-11.0, +11.0]` (`topY = 0.18`), while `Gang_Masjid` (`X = [-335, -14]`), `Gang_Kenanga` (`X = [14, 236]`), `Gang_Mawar` (`X = [14, 236]`), `Gang_Cempaka` (`X = [-335, -14]`), `Gang_UtaraLuar_W/E`, and `Gang_SelatanLuar_W/E` terminate at `X = ±14.0` (`topY = 0.22`). This leaves a **`3.0 × 10.0` stud strip of bare `Baseplate` grass (`topY = -0.08`, a `0.30`-stud drop!)** right across every E-W gang mouth, plus `1.0`-stud grass slits (`Z = ±149..150`, `±160..161`) inside the 12-stud `TrotoarNS` breaks.
  - Similarly, `Gang_Sawah_N/Mid/S` (`X = [167, 177]`), `Gang_Melati_N/Mid/S` (`X = [-177, -167]`), and `Gang_BaratLuar_N/Mid/S` (`X = [-290, -280]`) terminate at `Z = ±42.0` and `Z = ±62.0`, leaving **`1.0 × 10.0` stud bare grass trenches** before `JalanRaya_Utara_*` (`Z = [43, 61]`) and `JalanRaya_Selatan_*` (`Z = [-61, -43]`) at all 12 N-S gang intersections.
- **Studio Fix (`fix_04_plots_and_gangs.luau` Step 1):**
  - Extends all 17 `Gang_*` segments directly to `±11.02` / `±42.98` / `±61.02` (`0.02`-stud anti-z-fight inset from asphalt, `0` coplanar overlap) and installs `RoadsAndGangs.MulutGangThresholds` (`Ambang_*` concrete threshold strips at `topY = 0.20` creating smooth `0.18 -> 0.20 -> 0.22` transitions + `BahuTrotoar_*` brick return shoulders sealing all 1-stud sidewalk gaps).

### Finding 4.2 — Rotated Plots (`Plot_3` `-90°` & `Plot_6` `+90°`) Missing Mid-Gang `PortalGang` Arches & `3.0`-Stud Front Setback Curb Gap (`HIGH`)
- **Evidence (`world_telemetry.json` & `02_roads_alun2.luau` / `03_plots.luau`):**
  1. **Missing Mid-Gang Portals:** Players assigned to `Plot_3` (`[136, 0.22, 0]`) or `Plot_6` (`[-136, 0.22, 0]`) spawn at `Bundaran` `(0, 0, 0)` and walk East/West along `JalanRaya_Utara` (`Z = +52`) or `JalanRaya_Selatan` (`Z = -52`), turning into **`Gang_Sawah_Mid` (`X = 172, Z = -43..+43`)** or **`Gang_Melati_Mid` (`X = -172, Z = -43..+43`)**. However, `PortalGang_GgSawah` (`[172, 0, +68]`) and `PortalGang_GgMelati` (`[-172, 0, +68]`) were placed on the northern blocks (`76.94` studs away!), leaving **0 gang portals** at either entrance to `Plot_3` or `Plot_6`.
  2. **Asymmetric Setback & Narrow Entrance Apron:** `Plot_1, 2, 4, 5` have `PlotGround` front edge (`Z = ±162`) `2.0` studs from their gang (`Z = ±160`), whereas `Plot_3` (`X = 164` vs `167`) and `Plot_6` (`X = -164` vs `-167`) sit **`3.0` studs back** from their gang, with no gang-side drainage ditch on `Gang_Sawah_Mid` West (`X = 167`) or `Gang_Melati_Mid` East (`X = -167`). In addition, `JembatanMasukKavling` (`width = 46.0`, `local X = -23..+23`, `topY = 0.40`) was narrower than the `49.0`-stud gate opening (`local X = -24.5..+24.5`), leaving `SpawnPoint` (`local X = -24.0`) and `ExitPoint` (`local X = +24.0`) at the outer edge next to a `0.50`-stud drop to grass, and `0.22 -> 0.40` formed a single `0.18`-stud step.
  3. **Portal Subtitle Orientation:** `PortalGang_GgMasjid` (`[-18, 155]`) and `PortalGang_GgCempaka` (`[-18, -155]`) had `yaw = +90°` (`Front` facing `-X` into the gang instead of `+X` toward `JalanRaya_NS`), flipping outward/inward subtitles relative to `Gg. Kenanga` and `Gg. Mawar`.
- **Studio Fix (`fix_04_plots_and_gangs.luau` Steps 1, 2 & 4A):**
  - Builds 4 color-matched mid-gang portals (`PortalGang_GgSawah_MidU` `(172, 0.22, 36.8)`, `PortalGang_GgSawah_MidS` `(172, 0.22, -36.8)`, `PortalGang_GgMelati_MidU` `(-172, 0.22, 36.8)`, `PortalGang_GgMelati_MidS` `(-172, 0.22, -36.8)`) with `11.16`-stud vertical clearance (`>= 2×` R15 height) and `0` road/pole/walker overlap, reducing `nearestPortalDist` for `Plot_3` & `Plot_6` to **`51.23` studs**.
  - Normalizes outward boulevard-facing vs inward gang-facing subtitles and adds `UIStroke` borders/text strokes on all 10 `PortalGang_*` signs.
  - Widens `JembatanMasukKavling` to **`49.2 × 0.28 × 4.4`** (`local Z = -29.9`, covering `SpawnPoint`/`ExitPoint` at `X = ±22.8` and overlapping `Gang_Sawah_Mid`/`Gang_Melati_Mid` cleanly by `1.1` studs), adds `AmbangRampKavling` (`topY = 0.31`, turning `0.22 -> 0.42` into two effortless `0.09`-stud micro-steps), and seals flanking verges with `BahuDepanKavling_L/R` + `SelokanSawah_W_Mid*` / `SelokanMelati_E_Mid*`.

### Finding 4.3 — Roof Signage (`SignSlot` / `SignAnchor`) Missing `SignAnchor` & Hardcoded Green `SurfaceGui` Overriding Non-Green Plot Colors (`HIGH`)
- **Evidence (`world_telemetry.json`, `m4_3_six_plots_active_kampung.png`, `03_plot_anchors_and_prefabs.luau` L642–660 & `src/server/PlotService.luau` L579–599):**
  1. `world_telemetry.json` recorded `signAnchor = None` across all 6 plots because only `SignSlot` existed, whereas `PlotService.luau` (`plot:FindFirstChild("SignSlot") or plot:FindFirstChild("SignAnchor")`) and audit tooling reference `SignAnchor`.
  2. In `ReplicatedStorage.Assets.Signs` (`sign_0..sign_3`, `sign_level_0..1`), `SignGui_Front.Background` had `BackgroundTransparency = 0` with hardcoded green `(22, 132, 76)` (or brown `(152, 112, 68)` on `sign_0`). Because `PlotService.applyAccentAndTextToSignContainer` tints `BasePart.Color = accent` **without** updating `Frame.BackgroundColor3`, every non-green plot (`Plot_2` Blue, `Plot_3` Red, `Plot_4` Gold, `Plot_5` Orange, `Plot_6` Purple) rendered a clashing **bright green roof sign** in Play mode (visibly confirmed on purple `Plot_6` in `m4_3_six_plots_active_kampung.png`).
  3. Roof signs only had a `Front` `SurfaceGui` (blank from behind) and lacked dark text strokes (`UIStroke`), reducing readability on bright warm accents (`Plot_4` Gold, `Plot_5` Orange) and against same-colored roofs (`cat4_*.png`).
- **Studio Fix (`fix_04_plots_and_gangs.luau` Steps 3 & 4B):**
  - Sets `Background.BackgroundTransparency = 1.0` on `sign_0..3` & `sign_level_0..1` in `ReplicatedStorage.Assets.Signs` (keeping `sign_4` Metal LED board's intentional dark slate `(22, 42, 48)` at `0.04`), so `SignBoard.Color` (tinted by `PlotService` to each plot's `AccentColor`) shows through 100% on all 6 plots with zero `src/` modification required!
  - Adds creamy-gold border `UIStroke` (`Thickness = 5`), dark text `UIStroke` (`Thickness = 2.2` / `1.8`) on `Title`/`Subtitle` + `PapanDepanKasir`, and double-sided `SignGui_Front` + `SignGui_Back` (`SignRole = "title"/"subtitle"`, `AutoLocalize = false`).
  - Creates/syncs `SignAnchor` alongside `SignSlot` at `local Y >= 14.6` with iron roof-mounting struts (`TiangPenyanggaPlangAtap_1/2`) and mounts a pre-tinted double-sided `ActiveSign` in `VisualMounts.Sign` for crisp Edit-mode visibility.

### Finding 4.4 — `StatusSign` (`BUKA / ISTIRAHAT`) Floating Bracket, Missing `StatusSign` Model Wrapper & Oblique Overlap with `PapanDepanKasir` (`MEDIUM`)
- **Evidence (`world_telemetry.json`, `cat1_gang_panorama_warga.png`, `cat4_plots_1_2.png` & `fase2_4_depan_plot.png`):**
  - `Stage0_StatusSignVisual` at `local (-24.6, 8.2, -13.8)` had a horizontal `BracketBar` floating in mid-air with no hanger rods connecting up to the canopy structure (`cat1_gang_panorama_warga.png`, `fase2_4_depan_plot.png`).
  - From oblique boulevard views (`cat4_plots_1_2.png` `Plot_2`), `(-24.6, 8.2, -13.8)` visually overlapped `PapanDepanKasir`, and `StatusPlaque` (`3.0 × 1.45`) was small from street distance with a tight `RestModePrompt.MaxActivationDistance = 9` (`ΔY = 4.8` studs above player `HumanoidRootPart`).
  - `world_telemetry.json` reported `statusSign = None` because `Stage0_StatusSignVisual` had no `StatusSign` wrapper `Model`.
- **Studio Fix (`fix_04_plots_and_gangs.luau` Step 4C):**
  - Moves `StatusSignAnchor` slightly outward and lower to `local (-25.4, 7.65, -14.8)` (clear of `PapanDepanKasir` sightlines and queue labels), raises `RestModePrompt.MaxActivationDistance` to `12` (within `PlotService`'s `14.5`-stud server check), enlarges `StatusPlaque` to `3.8 × 1.75 × 0.26` with wood border trim, warm `PointLight` (`Brightness = 0.24`), `UIStroke` text outlines, real wrought-iron vertical ceiling hanger rods + top mounting plate (`Y = 7.65..11.35`) anchored into the canopy underside, and wraps `Stage0_StatusSignVisual` inside a `StatusSign` `Model` (100% compatible with `PlotService.updateStatusSignVisual` recursive search).

### Finding 4.5 — `QueueNode_07` Inside `MotorWargaParkir1` (`0.60` Studs!), Scooter Clipping Potted Plant, and `SepedaTerasLoket` Crashed Into Waiting Sofa (`CRITICAL`)
- **Evidence (`world_telemetry.json`, `cat1_gang_panorama_warga.png`, `fase2_4_depan_plot.png`, `fase2_5_dalam_plot.png` & `m4_1_seasonal_event_hud.png`):**
  1. Across all 6 plots, `MotorWargaParkir1` sat at `local (-28.2, 2.54, -16.2)` (`ScooterRim` at `(-29.39, 1.33, -18.50)`):
     - **`QueueNode_07` sat at `local (-27.6, 0.44, -16.2)` — just `0.60` studs from `MotorWargaParkir1`'s center!** Queuing R15 customers stood directly inside the yellow scooter body (`fase2_4_depan_plot.png`), while the scooter itself clipped straight through the front-left potted palm & pillar (`cat1_gang_panorama_warga.png` bottom-left).
  2. In `build_mega_kampung_03_plots.luau` L211 & L241, `SepedaTerasLoket` was placed at `(12.2, 0.42, -17.2)` *before* `starterShift = (-12.0, 0, +1.5)` shifted all descendants, landing it at **`local (+0.2, 1.86, -15.7)`** — right in the middle of the starter ruko terrace entrance, colliding with `KursiTunggu1..4`, the blue trash bin, and `ActiveSeating` (`m4_1_seasonal_event_hud.png`).
  3. `QueueNode_01, 03, 11` shared `local X = -16.8` and `QueueNode_02, 05, 12` shared `local X ≈ -22.5`, causing overhead `CustomerOverhead` `BillboardGui` pills to stack directly over one another from cashier POV (`fase2_5_dalam_plot.png`).
- **Studio Fix (`fix_04_plots_and_gangs.luau` Step 4D):**
  - Relocates `MotorWargaParkir1` to a dedicated front-left courtyard parking bay `local (-28.6, _, -22.6)` and `SepedaTerasLoket` to a matching front-right courtyard parking bay `local (+28.4, _, -22.6)` (marked with thermoplastic yellow parking lines, snapped to `0.000` bottom gap on `PlotGround` `topY = 0.42`, `Anchored = true, CanCollide = false, CanQuery = false`).
  - Re-layouts `QueueNode_01..12` into a spacious 4-lane staggered zigzag grid (`local X ∈ [-22.8, -7.8]`, `local Z ∈ [-13.8, -24.0]`), guaranteeing **`>= 4.15` studs pairwise spacing**, **`>= 6.6` studs clearance** from parked vehicles/pillars/planters, and `CFrame.lookAt` orientation toward `Counter_1.CustomerSpot`.
  - Aligns `KursiTunggu1..4` cleanly along `SeatNode_01..04` and tucks the terrace trash bin beside the outer-right terrace column (`local (7.8, _, -15.2)`).

### Finding 4.6 — `ExpansionWing_1/2` Blocked Sightlines, Missing `Wing2_WallLeft`, Impaled `Counter_2` Staff Chair & Missing Wing Night Lights (`HIGH`)
- **Evidence (`build_mega_kampung_03_plots.luau` L357–454 & `m4_1_seasonal_event_hud.png`):**
  1. **Blocked Sightline & Customer Walkway into `ExpansionWing_2`:** `Wing1_BackWallL` (`X = 8.75..16.25, Z = 6.4`) blocked the entire left customer walkway (`X = 9.0..15.2`) past `Wing1_DeskBody` (`X = 15.25..25.75`) and occluded the left half of `Counter_3` (`X = 11.75..21.25`) and `Wing2_VipPlaque` (`X = 11.9..21.1`), while `Wing1_DeskBody` occluded the `X = 16.25..23.45` doorway.
  2. **Missing Left Exterior Wall on `ExpansionWing_2`:** `ExpansionWing_2` (`Z = 6.3..25.3`) had right (`X = 31.0`) and back (`Z = 25.0`) walls, **but zero left wall (`X = 8.15`)** behind where `RukoArchitecture` ends (`Z ≈ 15.8..25.0`), leaving an open gap to the rear grass.
  3. **Impaled `Counter_2` Staff Chair:** `Wing1_ChairSeat` (`local (20.5, 1.9, -0.5)`, `CanCollide = true`) and `Wing1_ChairBack` (`(20.5, 3.1, 0.4)`) were placed at the **exact `(X, Z)` center of `Counter_2.EmployeeSpot` (`(20.5, 0.62, -0.5)`)**, impaling `KasirNPC_P*_C2` and obstructing players standing behind `Counter_2`. Meanwhile `ExpansionWing_2` lacked a staff chair behind `Counter_3`, and both wings had `0` `PointLight`s (dark during night cycle).
- **Studio Fix (`fix_04_plots_and_gangs.luau` Step 4E):**
  - Reshapes `Wing1_BackWallL` (`X = 8.0..9.6`), `Wing1_BackWallR` (`X = 24.15..30.95`), and `Wing1_BackHeader` (`Y = 10.85..14.45`) into a **`14.55`-stud wide × `10.4`-stud tall sightline archway** with accent trim, giving a direct unobstructed sightline & walkway from `ExpansionWing_1`'s front entrance straight to `Counter_3` and `Wing2_VipPlaque`.
  - Adds `Wing2_WallLeft` + `Wing2_WallLeftLow` (`X = 8.15`, spanning from `RukoArchitecture`'s measured rear Z to `Z = 25.0`).
  - Offsets `Wing1_ChairSeat`/`Wing1_ChairBack` `+2.4` studs laterally from `Counter_2.EmployeeSpot` (`OrigCanCollide = false`), adds matching `Wing2_ChairSeat`/`Wing2_ChairBack` `+2.4` studs beside `Counter_3.EmployeeSpot`, adds `Wing1/2_KarpetKasir` floor mats, warm ceiling lights (`Wing1/2_Light`, `Brightness = 0.32 <= 0.45`, `Range = 16`, `Shadows = false`), and VIP lounge props (`Wing2_VipTeaTray`, `Wing2_CornerPot`/`Wing2_CornerPlant`), while preserving hidden Edit-mode state (`Transparency = 1, CanCollide = false, CanQuery = false, Enabled = false` + `Orig*` & `PlotTint` attributes).

### Finding 4.7 — Starter Ruko Interior Props: Back-Wall Shelf Clipping `KalenderWarga2026` & `PosterLayananResmi`, and `KipasAnginBerdiri` Corner Overlap (`LOW–MEDIUM`)
- **Evidence (`m2_2_expanded_wing_kasir.png` & `m4_1_seasonal_event_hud.png`):**
  - The back-wall 4-tier dark supply rack between `KalenderWarga2026` (`"DESEMBER 2026"`) and `PosterLayananResmi` (`"MELAYANI PEMBAYARAN RESMI / PULSA..."`) clipped the lower-right corner of the calendar and the initial `"P"` of `"PULSA"`.
  - `KipasAnginBerdiri` (`local (-23.1, _, +14.15)`) was shifted by `starterShift` into the rear-left photocopier corner.
- **Studio Fix (`fix_04_plots_and_gangs.luau` Step 4F):**
  - Dynamically measures the local `maxY` of back-wall shelves in `CreatorStoreProps` and lifts `KalenderWarga2026` & `PosterLayananResmi` cleanly above `shelfMaxY + 0.24` (idempotent: subsequent runs see `sMin.Y >= shelfMaxY + 0.18` and apply `0` shift).
  - Grounds `KipasAnginBerdiri` on the interior ceramic floor at `local (-25.0, _, 5.2)` angled `-53°` (`LookVector` pointing diagonally across the waiting seats & cashier desk, clear of the photocopier and `ACSlot_1`).
  - Verifies all `Counter_1..3` anchors/prompts (preserving M4-verified `3D_INVARIANT_PASS` equipment & seating rotations untouched) and enforces `ClickablePrompt = false`, `RequiresLineOfSight = false`, `Enabled = false` Edit baseline, and `0` stray scripts.

---

## 3. Recommended Optional Code Improvements (`src/` — Documented Only, Not Edited)

Per audit rules (`Do NOT edit src/ files directly; document any code change needed clearly in findings_04_plots.md`), **no `src/` change is required** for all repairs above to work immediately in both Edit and Play mode (because `fix_04_plots_and_gangs.luau` updates `ReplicatedStorage.Assets.Signs`, `StatusSign`, `SignAnchor`, `QueueNodes`, `ExpansionZones`, and `RoadsAndGangs` in full compliance with `PlotService.luau` and `CustomerVisualController.luau`).

For future defense-in-depth in `src/`, two small enhancements are recommended:

1. **`src/server/PlotService.luau` (`applyAccentAndTextToSignContainer`, lines 589–599) — Tint Opaque `SurfaceGui` Background Frames on Non-Metal Signs:**
   - *Why:* `fix_04_plots_and_gangs.luau` already fixes `ReplicatedStorage.Assets.Signs.sign_0..3` by setting `Background.BackgroundTransparency = 1.0` so `SignBoard.Color = accent` shows through. If a future artist adds a new non-Metal sign prefab with an opaque `Frame.BackgroundTransparency == 0`, also tinting `Frame.BackgroundColor3 = accent` (when `container.Name ~= "sign_4"` and `board.Material ~= Enum.Material.Metal`) prevents hardcoded green `SurfaceGui` backgrounds from masking plot `AccentColor`:
   ```luau
   -- Inside applyAccentAndTextToSignContainer (PlotService.luau ~L594):
   elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
       visitedGuis[d] = true
       if tintParts and typeof(accent) == "Color3" then
           local parentPart = d.Parent
           if parentPart and parentPart:IsA("BasePart") and parentPart.Material ~= Enum.Material.Metal then
               local bg = d:FindFirstChild("Background")
               if bg and bg:IsA("Frame") and bg.BackgroundTransparency < 0.95 then
                   bg.BackgroundColor3 = accent
               end
           end
       end
       applyTextToSignGui(d, titleText, subtitleText)
   ```

2. **`src/client/CustomerVisualController.luau` (`resolveTargetCFrame`, lines 417–441) — Multi-Waypoint Dogleg Routing for `Counter_2` & `Counter_3` Customers:**
   - *Why:* `CustomerVisualController` currently interpolates R15 customer rigs in a straight line from `SpawnPoint` / `QueueNode_01` to `Counter_2.CustomerSpot` (`local 20.5, -8.8`) or `Counter_3.CustomerSpot` (`local 16.5, +12.2`). Routing `Counter_3` arrivals via an intermediate courtyard-to-wing threshold point (`originCf * Vector3.new(13.2, 0.62, -14.5)`) before entering `ExpansionWing_1`'s widened `14.55`-stud archway (`X = 9.6..24.15`) would ensure walking animations never cut diagonally across the Starter Ruko's right corner wall on transition frames.
