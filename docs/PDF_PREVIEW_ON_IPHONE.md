# The blank PDF preview on iPhone: problem and solution

Steps 3.3c, 3.3d and 3.3e, December 2026. Gedfa Connect (Flutter web).

---

## 1. The problem in one paragraph

The FA, referees and teams open the **official team sheet** as a PDF in the app. On a laptop in
Chrome the screen showed a preview of the sheet. On an **iPhone** (Safari, or the website saved to
the home screen) the preview was a **blank white page**. **Print** and **Download** still worked and
showed the full sheet, so the PDF itself was fine: only the preview was broken.

## 2. How the preview is made (the "relay race")

Showing the preview is a relay of four runners. Each one passes the baton to the next:

| # | Runner | What it does |
|---|--------|--------------|
| 1 | **Our app** (`pdf` package, Dart) | Writes the team sheet as a PDF file. |
| 2 | **pdf.js** (a JavaScript library the browser downloads from unpkg.com) | Reads the PDF and **draws the page as a picture** (a PNG). |
| 3 | **The `printing` package** | Takes that picture and hands it to Flutter. |
| 4 | **The screen** | Shows the picture as a white page with a shadow. |

Print and Download skip runners 2 to 4: they hand the PDF straight to the browser. That is why they
always worked.

## 3. What was really wrong (the root cause)

**Runner 2 failed.** The `printing` package uses **pdf.js version 6**, which was built for the newest
browsers. On the iPhone 8's Safari (iOS 16.7), pdf.js 6 ran without any error but **drew nothing**: an
empty picture of the right size. The app then showed that empty picture, and you saw a white page.

How we know: the app now checks how much **ink** is on the picture before showing it. On the iPhone 8
it reported:

```
pdf.js legacy · 1028×1455 px · ink 0.00% · iPhone; CPU iPhone OS 16_7_16 like Mac OS X
```

"ink 0.00%" means the picture was the right size but completely empty: pdf.js drew nothing.

## 4. The solution

**Give each browser the pdf.js it can actually run.**

When the website starts, `web/index.html` checks whether the browser has the very new JavaScript
features that pdf.js 6 needs:

- **Yes** (for example current Chrome): it uses **pdf.js 6** (the newest, the default).
- **No** (for example Safari on iPhone): it uses **pdf.js 4.10.38, "legacy" build**. That version was
  made while iOS 16 was still current, and its legacy build brings its own copies of the newer
  features ("polyfills").

That fixed it: the iPhone 8 now shows the sheet.

Two more things were added along the way, and they stay:

1. **A safety net.** If a picture ever comes out blank again (any phone, any reason), the user does
   **not** see a white page. They see "Your sheet is ready" with Print and Download, and a small
   **Details** line (the "clue line") that says which pdf.js was used, the picture size, the ink and
   the device. One screenshot of that line tells a developer where it failed.
2. **Safari shows the page as a normal web picture.** In Safari the preview picture is placed in the
   screen as an ordinary web `<img>`, made a little smaller (1.5 times the screen, at most 1400
   pixels wide) so older iPhones, which have little memory for pictures, are not strained. It scrolls,
   and a double-tap zooms in or out, like the preview on Android.

**Nothing changed in `pubspec.yaml`.** The Dart packages (`printing` 5.15.1, `pdf` 3.13.1) are the
same. Only the **JavaScript** pdf.js that each browser downloads is chosen differently.

## 5. Who gets what now

| Device / browser | Preview made by | pdf.js |
|------------------|-----------------|--------|
| Android app, a future App Store app | The phone's own PDF tools | none |
| Chrome / Edge / Firefox on a laptop, Chrome on Android | The `printing` package's preview | 6 (newest) if the browser has every new feature, otherwise 4.10.38 legacy |
| Safari on iPhone / iPad / Mac (and every iPhone browser) | Our Safari preview (web picture) | 4.10.38 legacy (until Safari has every feature pdf.js 6 needs; then 6 automatically) |
| Anything where the picture comes out blank | "Your sheet is ready" + Details line | (whichever it got) |

## 6. How we found it (the investigation, in order)

This is worth knowing, because the first guesses were wrong, and the way out was **measuring**.

1. **Tested each runner on its own** (on the laptop). pdf.js alone drew the sheet. The `printing`
   package's picture was correct. So on the laptop, everything worked.
2. **Copied Safari on the laptop.** Downloaded **WebKit** (Safari's engine) with the **Playwright**
   testing tool and opened the app "as an iPhone 8". It showed a white page there too, and some tests
   suggested the problem was in Flutter's drawing.
3. **First fix (3.3c):** on iPhone, skip the preview and show "Your sheet is ready". It worked, but
   iPhone users had no preview.
4. **Second fix (3.3d):** show the picture as a normal web `<img>` instead of Flutter's drawing.
   It worked in WebKit on the laptop, **but the real iPhone 8 was still white.**
   **Lesson:** a copy of a browser on a laptop is not the real phone. The laptop had the newest
   WebKit; the iPhone 8 has the older iOS 16 Safari.
5. **Measured on the real phone (3.3e part 1):** added the ink check and the clue line. The real
   iPhone 8 said `ink 0.00%`: pdf.js itself drew nothing. Now we knew the real cause.
6. **Real fix (3.3e part 2):** older browsers get pdf.js 4.10.38 legacy. Checked on the laptop that
   pdf.js 4 works with our `printing` package (WebKit and Chrome), then the **real iPhone 8 showed the
   sheet.** Fixed.

In hindsight, step 4 (the web picture) was probably not needed for the fix; the real cause was pdf.js 6
on old Safari. It is kept because it works well, it gives us the safety net, and it keeps the picture
light for older phones.

## 7. Files touched

Nothing in `pubspec.yaml` changed (no package was added, removed or downgraded).

| File | What changed | Why |
|------|--------------|-----|
| `web/index.html` | The pdf.js choice: `pdfJsModernOk` checks the new JavaScript features; if any is missing, `dartPdfJsBaseUrl` points to `https://unpkg.com/pdfjs-dist@4.10.38/legacy/build/` | **The real fix**: old Safari gets a pdf.js it can run |
| `lib/features/team_sheets/presentation/official_sheet_screen.dart` | `sheetPreviewFor` (who gets which preview); `_SafariPreview` (makes the picture, checks the ink, shows it, scrolls, double-tap zoom); `pageInkShare` and `blankPageInk` (the ink check); `_PreviewUnavailable` ("Your sheet is ready" with the Details line) | The Safari preview and the safety net |
| `lib/features/team_sheets/presentation/widgets/web_page_image.dart` (new) | Picks one of the two files below (a "conditional import") | Web-only code must not break the Android build |
| `lib/features/team_sheets/presentation/widgets/web_page_image_web.dart` (new) | Web: the `<img>` in the screen (`HtmlElementView.fromTagName`, see-through for taps), the browser's name tag, which pdf.js was loaded | Safari preview and the clue line |
| `lib/features/team_sheets/presentation/widgets/web_page_image_io.dart` (new) | Apps: empty stand-ins | Lets the Android app build |
| `test/official_sheet_test.dart` | Tests for `sheetPreviewFor` (real browser name tags) and the ink check | So a later change can't quietly break it |
| `docs/ROADMAP.md`, `docs/DATA_MODEL.md`, `docs/TEST_PLAN.md`, `CLAUDE.md` | Log lines, version bumps, test steps | Project records |

Commits: `e4ed1af` (3.3c), `e1b52a2` (3.3d), `682ebb3` (3.3e part 1), `59745af` (3.3e part 2).

### Reading order

1. `web/index.html`: the `<script>` block with `pdfJsModernOk` (the real fix).
2. `official_sheet_screen.dart`: `sheetPreviewFor` near the top, then `body =` in `build`.
3. `official_sheet_screen.dart`: `pageInkShare`, then `_SafariPreview`, then `_PreviewUnavailable`.
4. `widgets/web_page_image.dart`, then `web_page_image_web.dart`.
5. The `sheetPreviewFor` and `pageInkShare` tests at the end of `test/official_sheet_test.dart`.

## 8. If someone meets the same problem

**Symptom:** a PDF preview in a Flutter web app (the `printing` package) is blank or white on some
browsers, while Print / Download work.

1. **Look at the Details line** on "Your sheet is ready" (or add a similar check): which pdf.js, how
   much ink. `ink 0.00%` means pdf.js drew nothing on that browser.
2. **Check the pdf.js version against the browser.** New pdf.js versions use brand-new JavaScript. An
   older browser needs the **legacy** build, and sometimes an **older** pdf.js.
3. **Point the `printing` package at a different pdf.js** by setting `window.dartPdfJsBaseUrl` in
   `web/index.html` before Flutter starts. With `printing` 5.15 the folder must contain
   `pdf.min.mjs` and `pdf.worker.min.mjs` (pdf.js 4.0 and newer; pdf.js 3.x does **not** work).
   Note: `dartPdfJsVersion` is ignored when `dartPdfJsBaseUrl` is set.
4. **Test on the real device.** A browser copy on a laptop (Playwright WebKit) is useful, but it is
   the newest engine and can mislead.
5. When upgrading the `printing` package later (step PU), check which pdf.js it uses and test the
   preview on an older iPhone again.

## 9. Words to know (for explaining it, or in an interview)

| Term | Plain meaning |
|------|---------------|
| **Rendering / rasterising** | Turning a document (the PDF) into a picture made of pixels. pdf.js rasterises each page onto a canvas. |
| **pdf.js** | Mozilla's JavaScript library that reads and draws PDFs in a browser (the PDF viewer in Firefox uses it). |
| **Canvas** | A drawing surface in a web page that JavaScript can paint on. pdf.js paints the page there. |
| **Browser engine** | The part of a browser that shows web pages: **WebKit** (Safari, and every browser on iPhone), **Blink** (Chrome, Edge), **Gecko** (Firefox). |
| **Legacy build** | A version of a library rewritten for older browsers, with **polyfills** included. |
| **Polyfill** | A small piece of code that adds a missing browser feature, so newer code can run on an older browser. |
| **Feature detection** | Checking whether the browser *has* a feature (`typeof Promise.try === 'function'`) before using it. More reliable than guessing from the browser's name. |
| **User agent (UA)** | The "name tag" a browser sends (e.g. "iPhone; CPU iPhone OS 16_7…"). We use it only to spot Safari on a Mac and for the clue line. |
| **User-agent sniffing** | Deciding behaviour from the user agent. Fragile; feature detection is preferred. |
| **CDN** (unpkg.com) | A content delivery network: a fast public server that hosts libraries like pdf.js. |
| **ES module (`.mjs`)** | Modern JavaScript file format loaded with `import`. `printing` 5.15 loads pdf.js this way, so pdf.js must be 4.0 or newer. |
| **Web Worker** | A background thread in the browser. pdf.js reads the PDF there so the page doesn't freeze. |
| **Flutter web renderer / CanvasKit / WebGL** | How Flutter draws on the web: it paints the whole screen itself on one canvas using the graphics chip (WebGL). |
| **Platform view (`HtmlElementView`)** | A normal web element (here an `<img>`) placed inside a Flutter screen. |
| **Hit testing / pointer events** | Deciding which element a tap belongs to. We made the `<img>` see-through for taps so Flutter gets the double-tap. |
| **Data URL / base64** | A picture written out as text (`data:image/png;base64,…`) so it can be used directly as an image address. |
| **DPI / device pixel ratio** | How sharp a picture is. Higher means sharper but more memory. We cap it for older iPhones. |
| **Conditional import** | Dart picks a different file on the web and on phones (`if (dart.library.js_interop)`). Keeps web-only code out of the Android app. |
| **Root cause analysis** | Finding the real reason, not just the symptom. Here: not "the screen is white" but "pdf.js 6 draws nothing on iOS 16". |
| **Reproduce (repro)** | Making the bug happen on purpose, so a fix can be checked. |
| **Instrumentation / diagnostics** | Adding measurements to the app (the ink check and Details line) so the real device tells you what happens. |
| **Graceful degradation / fallback** | When the best option fails, give the user a good second option ("Your sheet is ready" + Print / Download) instead of a broken screen. |
| **Progressive enhancement** | Give every user something that works, then the better experience to devices that can handle it (pdf.js 6 where possible, pdf.js 4 elsewhere). |
| **Headless browser / Playwright** | A browser run by a program, without a window, to test pages automatically. We used Playwright's WebKit to copy Safari on Windows. |
| **Regression test** | A test that keeps an old bug from coming back (the `sheetPreviewFor` and `pageInkShare` tests). |

## 10. A short way to tell the story (e.g. in an interview)

> **Situation:** In our Flutter web app, the PDF team sheet previewed fine in Chrome but showed a
> blank page on iPhones, while printing worked.
>
> **Task:** Make the preview work on iPhones without breaking other devices.
>
> **Action:** I broke the preview pipeline into its steps and tested each one. A laptop copy of
> Safari (Playwright WebKit) pointed me the wrong way at first, so I added diagnostics to the app
> itself: it measures how much "ink" is on the rendered page and shows a small details line. On a
> real iPhone 8 it showed 0% ink, which proved that pdf.js 6 rendered nothing on iOS 16 Safari. I
> used feature detection in `index.html` to serve older browsers pdf.js 4's legacy build, kept the
> newest pdf.js for modern browsers, and added a fallback so users never see a blank page.
>
> **Result:** The preview works on the iPhone 8, nothing changed for Chrome and Android, no package
> was downgraded, and any future failure shows a helpful message with the information needed to fix
> it.
