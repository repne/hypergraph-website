# Hypergraph Limited Website

Single-page static HTML & CSS website for **Hypergraph Limited** (zero JavaScript, zero external dependencies), configured for GitHub Pages on `hypergraph.limited`.

## Structure

- `index.html` — Single semantic HTML5 page with two service columns (**Cloud** and **AI**)
- `styles.css` — Self-contained stylesheet using system typography and the logo palette (`#356aa2`, `#dd5d06`, `#dbd6ca`)
- `CNAME` — GitHub Pages custom apex domain (`hypergraph.limited`)
- `.nojekyll` — Disables Jekyll processing on GitHub Pages
- `site.webmanifest` — Web App Manifest for Android/PWA icons
- `favicon.ico` — Multi-resolution ICO (`16x16`, `32x32`, `48x48`)
- `assets/logo.svg` & `assets/logo.png` — Canonical vector and 1024×1024 raster logo sources
- `assets/icons/` — Generated favicons, Apple Touch icon, PWA/maskable icons, logo PNGs, and Open Graph image
- `scripts/build-icons.sh` — Rebuilds all icon and logo sizes from the canonical logo

## GitHub Pages Setup

### 1. Push & Enable GitHub Pages

1. Create a repository on GitHub and push `main`:
   ```bash
   git remote add origin git@github.com:<USER_OR_ORG>/hypergraph-website.git
   git push -u origin main
   ```
2. In the GitHub repository, open **Settings → Pages**.
3. Under **Build and deployment → Source**, select **Deploy from a branch**, choose branch **`main`** and folder **`/ (root)`**, and click **Save**.
   - GitHub Pages automatically reads `CNAME` (`hypergraph.limited`) and `.nojekyll`.
4. Once DNS propagates, check **Enforce HTTPS** in **Settings → Pages**.

*(Optional security recommendation: verify ownership of `hypergraph.limited` under user/organization **Settings → Pages → Add a domain** via a DNS `TXT` record so no other GitHub repo can claim the domain.)*

### 2. DNS Records for `hypergraph.limited` (Primary Apex Domain)

At the DNS provider for `hypergraph.limited`, configure the official GitHub Pages apex `A` and `AAAA` records plus a `www` `CNAME` record (replace `<USER_OR_ORG>` with your GitHub username or organization name so GitHub automatically redirects `www.hypergraph.limited` to `https://hypergraph.limited`):

| Type | Host / Name | Value |
| :--- | :--- | :--- |
| `A` | `@` | `185.199.108.153` |
| `A` | `@` | `185.199.109.153` |
| `A` | `@` | `185.199.110.153` |
| `A` | `@` | `185.199.111.153` |
| `AAAA` | `@` | `2606:50c0:8000::153` |
| `AAAA` | `@` | `2606:50c0:8001::153` |
| `AAAA` | `@` | `2606:50c0:8002::153` |
| `AAAA` | `@` | `2606:50c0:8003::153` |
| `CNAME` | `www` | `<USER_OR_ORG>.github.io.` |

*(If your DNS provider supports `ALIAS` or `ANAME` records at the apex instead of `A`/`AAAA`, you can alternatively point `@` via `ALIAS`/`ANAME` to `<USER_OR_ORG>.github.io`.)*

### 3. Second Domain (`hypergraph.sh`)

GitHub Pages only allows **one** custom domain per repository (`CNAME` can only hold a single hostname, and GitHub's Let's Encrypt TLS certificate only covers that domain and its `www` subdomain). Do **not** point `hypergraph.sh` `A`/`AAAA` records directly at the same GitHub Pages repository, or visitors to `https://hypergraph.sh` will get a TLS certificate mismatch error.

To use `hypergraph.sh` alongside `hypergraph.limited`, pick one of these two approaches:

1. **DNS / CDN HTTPS 301 Redirect (Recommended)**
   Configure an HTTPS `301` redirect from `hypergraph.sh` (and `www.hypergraph.sh`) to `https://hypergraph.limited` at your domain registrar or DNS host (for example, Cloudflare Redirect Rules on the free plan, Porkbun URL forwarding, or Bunny DNS). This preserves a single canonical domain and works over HTTPS with zero extra repositories.
2. **Second GitHub Pages Repository (Pure GitHub Pages)**
   If your registrar does not support HTTPS apex forwarding, create a lightweight second GitHub repository with GitHub Pages enabled, set its `CNAME` file to `hypergraph.sh`, and configure the same GitHub Pages `A`/`AAAA`/`www` DNS records on `hypergraph.sh`. GitHub Pages will provision a valid Let's Encrypt certificate for `hypergraph.sh`, and that repository can either mirror this branch or serve a static `<meta http-equiv="refresh" content="0; url=https://hypergraph.limited/">` redirect page.

## Rebuilding Icons & Logo Sizes

Requires ImageMagick (`magick` or `convert`):

```bash
./scripts/build-icons.sh
```

## Local Preview

```bash
python3 -m http.server 8000
```
