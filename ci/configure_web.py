"""Patch the web files that `flutter create` generates, so the iPhone
home-screen app has the right name, colours and a loading screen."""
import json
import pathlib
import re

APP_NAME = "Club HDC Vote"
YELLOW = "#0A6755"  # page background (HDC teal)
BLUE = "#FFFFFF"  # loading text

root = pathlib.Path(__file__).resolve().parent.parent
web = root / "web"

index = web / "index.html"
html = index.read_text(encoding="utf-8")
html = re.sub(r"<title>.*?</title>", f"<title>{APP_NAME}</title>", html, flags=re.S)
html = re.sub(
    r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(")',
    rf"\g<1>{APP_NAME}\g<2>",
    html,
)
html = re.sub(
    r'(<meta name="apple-mobile-web-app-status-bar-style" content=")[^"]*(")',
    r"\g<1>default\g<2>",
    html,
)
html = re.sub(
    r'(<meta name="description" content=")[^"]*(")',
    r"\g<1>Voting day tracker for the team\g<2>",
    html,
)
extra_head = f"""
  <meta name="theme-color" content="{YELLOW}">
  <meta name="robots" content="noindex, nofollow">
  <meta name="apple-mobile-web-app-capable" content="yes">
  <style>
    html, body {{ background: {YELLOW}; margin: 0; }}
    #boot {{ position: fixed; inset: 0; display: flex; flex-direction: column;
            align-items: center; justify-content: center; gap: 16px;
            font: 600 16px -apple-system, system-ui, sans-serif; color: {BLUE}; }}
    #boot img {{ width: 96px; height: 96px; border-radius: 26px;
                box-shadow: 0 10px 24px rgba(0,0,0,.25); }}
  </style>
"""
if 'name="theme-color"' not in html:
    html = html.replace("</head>", extra_head + "</head>", 1)

boot = """
  <div id="boot"><img src="icons/Icon-192.png" alt=""><div>Opening Club HDC Vote</div></div>
  <script>
    window.addEventListener('flutter-first-frame', function () {
      var b = document.getElementById('boot'); if (b) b.remove();
    });
  </script>
"""
if 'id="boot"' not in html:
    html = re.sub(r"(<body[^>]*>)", r"\1" + boot.replace("\\", "\\\\"), html, count=1)
index.write_text(html, encoding="utf-8")
print("index.html patched")

manifest_path = web / "manifest.json"
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
manifest.update({
    "name": APP_NAME,
    "short_name": APP_NAME,
    "description": "Voting day tracker for the team",
    "background_color": YELLOW,
    "theme_color": BLUE,
    "display": "standalone",
    "orientation": "portrait-primary",
})
manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
print("manifest.json patched")
