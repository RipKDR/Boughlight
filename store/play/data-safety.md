# Google Play Data safety answers

Boughlight does not collect or share personal data. It has no accounts, ads, analytics, crash reporting or network calls.

- Does your app collect or share any of the required user data types? **No**
- Is all of the user data collected by your app encrypted in transit? **Not applicable — no data is collected or transmitted**
- Do you provide a way for users to request that their data be deleted? **Yes — all designs stay on the device and are deleted by clearing app storage or uninstalling. There is no server-side account data.**
- Data types collected: **None**
- Data types shared: **None**

Notes for reviewers:
- Photos chosen in the keepsake maker are cropped on-device and stored locally in the scene; they are never uploaded.
- PNG exports are written to the device Pictures/Boughlight folder only when the user taps Save PNG.
- Live wallpaper scenes are stored in app-private storage.
- Clipboard is written only when the user taps Copy code.
- The web edition uses local storage and a local offline cache; no analytics or third-party network requests.

Privacy policy: https://boughlight.vercel.app/privacy.html
