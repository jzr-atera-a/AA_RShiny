# Atera Operations Hub: constraints for every new version

This file applies to both apps:

- the **PC app** (R Shiny, `AteraOperationsHub_R_<version>.zip`), and
- the **phone app** (Flutter for Android, `AteraOperationsHub_Android_Flutter.zip`).

Every change, in any section of either app, must keep all of the rules below. If a change needs to break one, stop and ask the owner first; don't change the rule quietly.

Versions this file was written against: **phone 1.4.71**, **PC 1.4.67**.

---

## A. How to work (process rules)

1. The owner **uses the phone app** day to day. Never assume a problem report is about the PC app; ask if it isn't clear.
2. **Facts before code.** Before changing anything, establish what is actually broken with evidence: the owner's file, a log line or a screenshot. No fix may rest on a guess.
3. Before any code change, state in plain words what is broken, the evidence, and what will change. Change nothing until the owner says go.
4. **Change only what was asked.** Don't redesign, rename or "tidy" other sections while fixing one.
5. A fix is "done" only once it has been **checked**: tests run, the output file measured or opened, and on the phone where possible. Say exactly what was checked and what wasn't.
6. Never invent numbers, sizes, results or causes. If something isn't known, say so.
7. **Batch fixes**: gather all known problems, fix them together, and send one build, not one zip per fix.
8. Replies to the owner are short, in plain English, and lead with the answer.
9. Don't ask the owner to do checks that need tools or gestures their phone doesn't have (for example, "long-press the file for Details"). The app should report the facts itself.
10. When the owner asks something "in text", answer in text and don't build.

## B. Delivery and build (phone app)

11. The phone zip is always named exactly **`AteraOperationsHub_Android_Flutter.zip`**. Never add a version number or change the name.
12. The owner keeps the zip in **`C:\101_Code\mobile_apps temp`**, not in Downloads.
13. The project folder is **`C:\101_Code\mobile_apps temp\AteraOperationsHub_Android_Flutter`**.
14. The zip has **no top folder**: `pubspec.yaml` sits at the root of the zip.
15. The zip must **not** contain the Gradle build files, `key.properties` or `android/gradle.properties`. Those stay as they are on the owner's PC.
16. The build command stays short and the same each time:
    ```
    $d='C:\101_Code\mobile_apps temp\AteraOperationsHub_Android_Flutter'; $z='C:\101_Code\mobile_apps temp\AteraOperationsHub_Android_Flutter.zip'; Expand-Archive $z $d -Force; Set-Location $d; Select-String -Path pubspec.yaml -Pattern '^version'; flutter pub get; flutter build apk --release
    ```
17. Don't add `gradlew --stop`, JAVA_HOME changes or edits to `gradle.properties` to the command.
18. `version:` in `pubspec.yaml` (e.g. `1.4.71+71`) and `appVersion` in `lib/core/version.dart` must always be equal. Raise both on every release.
19. Every release adds a `whatsNew` entry in `lib/core/version.dart`, which the phone shows once as "What's new in <version>". Write it in plain words.
20. Before sending a zip, `flutter analyze --no-pub` must report **No issues found**.
21. Before sending a zip, `flutter test --no-pub test/td_arch_test.dart test/tiff_lzw_test.dart` must pass, along with any other test touched by the change.
22. New asset files must be listed in `pubspec.yaml` and, if the app cannot run without them, in `criticalAssets` in `lib/core/self_check.dart`.
23. At start-up the log line "all N bundled files are present" must stay true. Don't remove files that the self-check expects.

## C. Delivery and build (PC app)

24. The PC zip is named `AteraOperationsHub_R_<version>.zip`.
25. `APP_VERSION` in `R/app_extras.R` is raised on every release, and `WHATS_NEW` gets a note.
26. Scripts and styles are included through `hub_v()` (cache-busting query), so a new version is never served the old JavaScript. New script includes must use `hub_v()` too.
27. The PC app must start with `HUB_ROOT` set to its folder and load without errors.
28. The PC and phone apps keep **feature parity**: a fix or feature added to one is either ported to the other in the same batch, or listed as a known gap.

## D. Secrets and keys

29. API keys and credentials are never put in a zip, a log, a reply or a file shown to the owner.
30. On the PC, keys stay in the owner's keys folder (`C:/111_SecA/_q_api`). On the phone they stay in the keys folder shown at start-up (`/storage/emulated/0/SecA`).
31. Only the `*_EXAMPLE.txt` templates ship in the PC zip, never real credential files.
32. Start-up log lines about keys report only "ready / not found / tested OK", never key contents.
33. Only BigQuery and Claude connect at start-up. Other services connect when their own tab group is opened; keep it that way.

## E. Saved pictures: resolution (the long PNG fight, don't undo it)

34. Saved PNG, JPG, TIFF and GIF files must be **high resolution on every tab of every tab group**, on both apps.
35. **Phone, Knowledge pages** (Algorithms, Technical Designs, etc.) are captured by `__xCapture` in `assets/web/export_snapshot.js`. That is the path the owner uses; any picture change must be made and tested there.
36. `__xCapture` lays the copy out at a desktop width of at least 1,200 CSS px, widened up to 2,200 CSS px for a drawing shown smaller than its own size.
37. Each unit of a drawing gets at least **4 pixels at Standard and 5 at High**.
38. Phone pixel limits (`lib/bns/ui/html_view.dart`): **80 million at Standard (scale 4) and 100 million at High (scale 5)**. Don't lower them; at 40 million a long page shrank to about half size.
39. The capture is made in **bands** under the phone's 16,384 px canvas limit, and the bands are joined in two passes (`pixelsFromPngBands`), so only the whole picture and one band are in memory at once.
40. If the phone refuses a band, the capture starts again smaller and logs it ("the phone refused a picture piece"). Keep this fallback and its log line.
41. Every band is logged as "picture piece k of n made (W x H px, scale s)". Keep this; it is how a resolution problem is proven.
42. After a save, the notes include **"Picture (PNG, JPG, TIFF, GIF): W x H pixels."**, both in the save message and in the log line "files made in …". Don't remove it.
43. Proven reference: on phone 1.4.71, "Binary trees in trading" was saved at **5,986 × 10,062 px, scale 4**, PNG 2.9 MB. A new version must not give a smaller picture for the same page.
44. **Phone, snap path** (`lib/ui/diagram_export.dart`): wide drawings are laid out at their own width up to 2,200 CSS px, at scale 4 (5 at High), up to 8,000 px wide.
45. `DiagramSource.scale` defaults to 3. The HTML render width uses `renderWidth * scale / 1.5`, so the page layout doesn't change when the scale changes.
46. Native rendering (`MainActivity.kt` `renderHtml`) accepts widths from 200 to 16,384 px.
47. `captureBoundary` uses a pixel ratio of 4, capped at 30 million pixels.
48. Plotly charts are exported with `scale: 4` on both apps.
49. html2canvas exports (`diagram_export.js`, `bos_save.js`, infographic export) use scale 4 (5 at High) with size caps.
50. **PC** (`www/js/bos_save.js`): narrow drawings are widened up to 2,200 CSS px, at 4 pixels per unit (5 at High). Limits: 120 million pixels at Standard, 160 million at High.
51. PC footer strip: 4,000 px wide. Cytoscape PNG: scale 4, at most 9,000 px.
52. PC `std_build_files`: if memory runs out, it retries with a 0.75-wide smaller copy and adds a note saying so. It never fails silently, and `gc()` runs between steps.
53. PC GIFs are capped at 24 million pixels, and PDF bands are freed one by one (`rm(crop); gc()`).
54. PC `dg_device_write` draws at `hd = 3` (GIF frames at `hd = 1`).
55. Empty margins are trimmed from the picture (`trimPixels`), with the content centred and filling the width.

## F. Saved files: formats and sizes

56. Formats offered: HTML, PDF, PowerPoint, PNG, JPG, GIF, TIFF and SVG, plus CSV, Excel and text formats where the content has them.
57. **TIFF is LZW-compressed** (Compression 5, Predictor 2, strips of about 256 KB). Never go back to uncompressed TIFF, which made 60–100 MB files.
58. TIFF must stay pixel-identical to the PNG, and it must open in Windows Photos, Preview, Office, Photoshop and GIMP. `test/tiff_lzw_test.dart` must pass.
59. The decoder `_tiffLzw` and the encoder `_tiffLzwEncode` keep separate names.
60. Reference sizes for a large picture: PNG about 1–3 MB, TIFF about 1.5 MB, GIF, PDF and PPTX about 1 MB. A release must not jump far above these without a stated reason.
61. The PDF uses the same full-size picture as the PNG, split over pages of the chosen size (A4, Letter, A3, A5), and its note gives the page count and picture size.
62. An advanced architecture is saved as a **real vector SVG** (`tdArchSvgOf`), not a picture inside an SVG.
63. The saved HTML must keep working animations, with the Play button working in the saved file.
64. "Save, draw & export" must never fail with "Unsupported raw format: rgb" or "rgba". The raw-format handling must accept both, for all diagrams in all generate tabs of all tab groups.
65. LaTeX formulas requested by the checkbox must appear in the drawing and in every saved format, including advanced architectures and Six Sigma.
66. The capture waits for MathJax typesetting before measuring, so the picture contains everything under the drawing (formulas, sources, footer).
67. Every saved page gets the brand footer (logo and/or name), with page numbers if chosen, in the page's palette colours.
68. Saved file names use only letters, digits, spaces and `. _ -`.
69. "Overwrite a file of the same name": when off, the new file is saved as "name (1)". Folders are never doubled.
70. Files are saved in Group / Section / item folders (e.g. `AteraHub/Technical Designs/Algorithms/Finance/...`).

## G. Save interface (buttons and messages)

71. There is **one "Open the folder" button** after a save: the one in the "Saved N file(s) in <folder>" line above the drawing. The save box shows its own button only when there is no drawing to put that line on (`_bannerHasIt()`). Never show two.
72. The "Open the folder" button appears only after a save. Before that it is absent by design.
73. "Save, draw & export" runs three steps and reports which step it stopped at, with the reason, if it fails.
74. "Save, draw & export" is only considered stalled when nothing has moved for a while; its progress messages ("making the picture", "writing the PNG file") must keep updating.
75. Every save writes "[Save]" log lines (job taken, formats, pieces, files made, each file saved with its size, finished), shown in API Settings > Debug Console.
76. Errors are shown in plain words that say what to do next (e.g. "try again, or save fewer formats at once"), never raw exceptions alone.
77. The save box keeps: format chips, PDF page size, Quality (Standard / High), Overwrite, Phone folder with Change folder, Save to phone, and Save to Google Drive.
78. Known open issue, not to be "fixed" by removing features: after "Save, draw & export" the "✓ Saved…" message can disappear from the save box. The files and the log are correct.

## H. Storage (files, Drive, BigQuery)

79. Designs are saved and reopened through the same storage on both apps: files, Google Drive and BigQuery tables (project `atera-2`, dataset `business_strategy`).
80. A design saved and then reopened must give the same drawing (same text, type and architecture).
81. `HubExtrasStore.retitle(body, title)` keeps the extras (e.g. `arch`) when a design is renamed.
82. The header keys `design_level`, `architecture` and `drawing`, and the `@zone` block, are part of the saved text format. Don't rename or drop them.
83. Old designs without these keys must still open as Original designs.
84. Google Drive saving works only after API Settings > Drive - Knowledge Saves is set up. Until then the button says so instead of failing.

## I. Technical designs and advanced architectures

85. The **Original** designs stay. **Advanced** is an extra choice (Original/Advanced chips), never a replacement.
86. All **14 advanced architectures** stay, each with its reference design and its density (no simplified versions).
87. Each advanced architecture keeps one or two verifiable published references, shown in the References section.
88. The Dart engine `lib/bns/core/td_arch.dart` is a line-by-line port of `R/bns/utils_techdesign_zz_advanced.R`. A change to one must be made to the other.
89. All 28 golden SVGs in `test/golden_arch/` must match the R output **byte for byte** (trailing whitespace aside).
90. The Dart port copies R's number handling (half-even rounding, R's `round(x, 1)`, `as.character` number text). Don't "simplify" it.
91. In R, ops lists are read through `tda_ops_env()` (an environment), never with `o$...` on a list: `$` matches partial names (`o$s` matched `st`).
92. When Advanced is chosen with a Design item, the architecture is tuned with that item's elements (`applyArchKind`).
93. Claude's output budget for advanced designs stays at 24,000 tokens.
94. Advanced designs come with step animations (`data-anim-step`) in the app and in the saved HTML. `hub_anim.js` must not add the generic `.tds` animation when step animations exist.
95. Every design keeps its sections: header tags, Recommended summary, drawing in lanes, legend, When to use / When not to use, Flow, Components table with "Computed by the app" stats, Trade-offs, References and footer.

## J. Animations

96. Animations are optional: the user starts them, and the speed choices are 0.25x, 0.5x, 1x and 2x.
97. Play / Play story, Pause, Stop, Speed, Frame and Record video controls stay in the fixed part of the box (`hub_ctl.js`).
98. Animations must run in the app and in the saved HTML file.

## K. Content and interface

99. Empty output boxes show a placeholder (`hub_empty`) on the PC. Don't remove the wrappers in the suite tabs, bulk imports and visualizations.
100. Labels must not be cut off at a drawing's edge (`HubFit` runs before capture).
101. Never copy vendor logos, brand drawings or copyrighted characters into diagrams.
102. Palette choices apply to the page and to saved files in the same way.
103. Text size, full-screen, read-aloud and search controls in the top bar stay.
104. Existing tabs, tab groups and their order are not renamed, merged or removed as a side effect of other work.
105. Seed data, handbooks and catalogue entries (`assets/data/catalog.json`, `prompts.json`) are only added to, never cut, unless the owner asks.
106. Prompts sent to Claude keep their parameters (including `arch:`), so generated designs stay parsable.

## L. Performance and robustness

107. Picture work must fit in the phone's memory. Raise limits only together with lower-memory handling, as in rule 39.
108. A capture times out after 240 s with a clear message, and the page snapshot after 30 s.
109. Nothing blocks the interface without a progress message.
110. Network calls that fail say which service failed and what to check, in plain words.

---

**For any new chat working on these apps:** read this file first. Keep every rule above, change only what the owner asks for, and before saying something is fixed, prove it with a test, a measured file or a log line.
