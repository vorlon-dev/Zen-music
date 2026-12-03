# Zen Music Website

The official website for **Zen Music** — a free, open-source music player for
Android, Windows and iOS (beta) by [vorlon-dev](https://github.com/vorlon-dev).

Zen Music fetches data and streams audio using **publicly available, free
APIs** — it acts strictly as a client and hosts no audio content.

This folder (`docs/`) holds the website source. It lives on the `website`
branch so GitHub Pages can serve it directly.

## Enable hosting

1. Repository **Settings → Pages**
2. *Build and deployment → Source*: **Deploy from a branch**
3. Branch: **`website`**, Folder: **`/docs`** → Save
4. Site goes live at `https://vorlon-dev.github.io/Zen-music/`

## Pages

| File | Purpose |
| --- | --- |
| `index.html` | Landing page (hero, features, FAQ, download) |
| `faq.html` | Settings & FAQ guide |
| `privacy.html` | Privacy Policy |
| `terms.html` | Terms & Conditions |
| `status.html` | Service status of the public APIs Zen Music depends on |
| `donate.html` | Support the developer |

## Run locally

```bash
python -m http.server 8000
# open http://localhost:8000
```

## Replacing the screenshots & logo

The app-preview media (screenshots/videos in the "See it in action" section)
is currently hotlinked from the original site template as a placeholder, and
the logo is hotlinked from the app repository (`assets/icon/logo.png`). To
self-host everything:

1. Add your own captures under `docs/assets/app-preview/screenshots/` and
   `docs/assets/app-preview/videos/` (home, search, music, lyrics,
   music-recognition)
2. In `docs/index.html`, replace the hotlinked
   `https://raw.githubusercontent.com/kaunkrishna/Echo-Music-Site-Fork/...`
   media URLs with `./assets/app-preview/...`
3. To self-host the logo, add `logo.png` under `docs/assets/images/` and
   replace the hotlinked `assets/icon/logo.png` URL with `./assets/images/logo.png`

## Credits

Site layout adapted from the open-source Echo Music website template.
