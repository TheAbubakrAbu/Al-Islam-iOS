# theabubakrabu.github.io

![GitHub Pages](https://img.shields.io/badge/GitHub%20Pages-222222?logo=github&logoColor=white) ![Universal Links for Al-Islam, Al-Quran and Al-Adhan](https://img.shields.io/badge/Universal%20Links-Al--Islam%20%C2%B7%20Al--Quran%20%C2%B7%20Al--Adhan-0D96F6?logo=apple&logoColor=white) ![HTML, CSS and JavaScript](https://img.shields.io/badge/HTML%20%C2%B7%20CSS%20%C2%B7%20JavaScript-E34F26?logo=html5&logoColor=white)

The web side of the links shared from the Al-Islam, Al-Quran and Al-Adhan apps, such as

    https://theabubakrabu.github.io/alislam/?quran=2:255

With the app installed, the link opens that ayah, hadith or article in the app. Without it, the
app's page here leads to the App Store.

- `.well-known/apple-app-site-association` tells iOS which app owns which folder.
- `.nojekyll` lets GitHub Pages serve that dot folder. Do not remove it.
- `alislam/`, `alquran/`, `aladhan/` are the pages a visitor without the app sees, one per app.
- `links.css` and `links.js` are what those three pages share.
- `index.html` lists the three apps at the bare address.
- `404.html` hands links written as paths (`/alislam/quran/2/255`) to that app's page.

These files are copied here from the Al-Islam app's repository (`Website/public`, by
`Website/publish.sh`). Change them there, not here, or the next copy will undo the change.
