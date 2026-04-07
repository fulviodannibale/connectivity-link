# Connectivity Link Documentation Site

This site is built with [Hugo](https://gohugo.io/) and uses a custom Red Hat dark theme.

## Requirements

- Hugo Extended (latest)

## Run locally

```bash
cd docs
hugo server
```

The site will be available at `http://localhost:1313/connectivity-link/`

## Build for production

```bash
hugo --source docs --minify -d public
```

Static files will be generated in the `public/` directory.

## Structure

- `hugo.toml` — Hugo configuration
- `content/` — Markdown pages
- `layouts/` — HTML templates
- `static/` — CSS, JS, images, favicon
- `diagrams/` — Mermaid source files (.mmd)

## Deployment

The site deploys automatically to GitLab Pages via `.gitlab-ci.yml` on every push to `main`.

URL: `https://maximilianopizarro.gitlab.io/connectivity-link/`
