# Osmi Lab website

The public one-page site for the workshop: what the experience is, a video, tablet screenshots, photos and booking links.

- `index.html`: the whole site (HTML, CSS and JavaScript in one file)
- `photos/web/`: web-sized photos used on the page
- `screenshots/`: screens from the guest app
- `video/`: the experience video and its poster image

## Booking links

At the top of the script in `index.html` there is a `LINKS` block with one address per booking platform. A platform with an empty address is simply not shown.

## Running locally

Open `index.html` in a browser, or serve the folder:

```bash
python -m http.server 8000
```

## Known loose ends

- Only the web-sized photos are included here. The original full-size photos are not part of the repository.
- The video is about 22 MB. If the repository grows, consider hosting it elsewhere.
