# Fonts

All bundled, so the app never downloads a font (`allowRuntimeFetching` is
off in `lib/main.dart`) and looks right with no internet. All under the SIL
Open Font License 1.1 (https://openfontlicense.org).

- `Poppins-Regular`, `-Medium`, `-SemiBold` (`Poppins-OFL.txt`): the app's
  font. `google_fonts` finds them here by their **file names**: don't rename
  them. A new weight in `GoogleFonts.poppins(...)` needs its file here too
  (`test/fonts_test.dart` checks).
- `Roboto-Medium` (`Roboto-OFL.txt`): the "Continue with Google" button.
- `Caveat-SemiBold` (`Caveat-OFL.txt`): the referee's handwritten signature
  on the match report (4b).
- `NotoSans-Regular`, `-Bold`: the official team sheet PDF (3.3); it shows
  Twi letters such as ɛ and ɔ.
