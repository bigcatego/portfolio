<div align="center">

# Harmony Mncube — Portfolio

**A scroll-driven portfolio for a data engineer. Static, fast, and deployed with a `git push`.**

[![Deploy](https://github.com/bigcatego/portfolio/actions/workflows/deploy.yml/badge.svg)](https://github.com/bigcatego/portfolio/actions/workflows/deploy.yml)
![Hosting](https://img.shields.io/badge/hosting-S3%20%2B%20CloudFront-orange)
![Stack](https://img.shields.io/badge/stack-HTML%20%C2%B7%20CSS%20%C2%B7%20GSAP-0b6b80)
![Build step](https://img.shields.io/badge/build%20step-none-lightgrey)

### [🔗 View the live site → example.com](https://example.com)

</div>

---

## Contents

- [What this is](#what-this-is)
- [Highlights](#highlights)
- [Architecture](#architecture)
  - [Request path](#1-request-path-what-happens-when-someone-opens-the-site)
  - [Deployment pipeline](#2-deployment-pipeline-what-happens-on-git-push)
  - [Page architecture](#3-page-architecture-how-the-front-end-is-put-together)
- [Design decisions](#design-decisions)
- [Repository layout](#repository-layout)
- [Run it locally](#run-it-locally)
- [Deploy](#deploy)
  - [One-time setup](#one-time-setup)
  - [Every deploy after that](#every-deploy-after-that)
  - [Manual deploy (no GitHub)](#manual-deploy-no-github)
- [Editing content](#editing-content)
- [Accessibility and performance](#accessibility-and-performance)
- [Security](#security)
- [Cost](#cost)
- [Troubleshooting](#troubleshooting)
- [Roadmap](#roadmap)

---

## What this is

A single-page portfolio with one idea running through it: **a field of dots that behaves like water**. Cell towers ping, ripples travel across the grid, and the page scrolls as a stack of project "sheets". It mirrors the work it presents — real-time pipelines where an event (a customer walking near a store) ripples outward into an action.

There is no framework, no bundler and no build step. The deployable site is one HTML file, two vendored JavaScript files and two images.

## Highlights

| | |
|---|---|
| **Live ripple field** | A Canvas2D dot grid displaced by travelling ripples. Towers ping on their own; the pointer and clicks spawn more. Pauses when off-screen. |
| **Stacked project sheets** | Project cards stack with CSS `position: sticky`; the previous sheet scales back and dims as the next arrives. |
| **Scroll choreography** | GSAP ScrollTrigger drives text reveals, a scrubbed timeline line, animated counters and the contact panel rise. |
| **Theme-aware portrait** | Full-colour cutout in light mode, halftone dots in dark mode. Chosen by the theme, redrawn on toggle. |
| **Light and dark** | Follows the system setting, with a manual toggle that is remembered. |
| **Respects reduced motion** | Every animation has a static equivalent. The page is complete at rest. |

## Architecture

### 1. Request path: what happens when someone opens the site

```mermaid
flowchart LR
    V([Visitor]) -->|HTTPS| CF["CloudFront<br/>edge cache, HTTP/2+3,<br/>security headers"]
    CF -->|"cache hit"| V
    CF -->|"cache miss<br/>signed with OAC"| S3[("S3 bucket<br/>private, all public<br/>access blocked")]
    S3 --> CF
    V -.->|"fonts only"| GF["Google Fonts"]

    classDef edge fill:#0b6b80,color:#fff,stroke:#0b6b80
    classDef store fill:#11262f,color:#e9e4d6,stroke:#11262f
    class CF edge
    class S3 store
```

- The bucket is **not** a website endpoint and is not public. Only this CloudFront distribution can read it, through Origin Access Control.
- Unknown paths return `index.html` with a `404` status, so a mistyped URL lands on the site rather than a raw S3 error.
- The only third-party request is Google Fonts. The animation library is self-hosted.

### 2. Deployment pipeline: what happens on `git push`

```mermaid
sequenceDiagram
    autonumber
    actor Dev as You
    participant GH as GitHub (main)
    participant GA as GitHub Actions
    participant STS as AWS STS (OIDC)
    participant CFN as CloudFormation
    participant S3 as S3 bucket
    participant CF as CloudFront

    Dev->>GH: git push origin main
    GH->>GA: trigger deploy.yml
    GA->>STS: present short-lived OIDC token
    STS-->>GA: temporary credentials<br/>(only if repo and branch match)
    GA->>CFN: deploy template.yaml (no-op if unchanged)
    GA->>S3: upload index.html (no-cache)
    GA->>S3: sync js/ (7 days) and assets/ (30 days)
    GA->>CF: invalidate /*
    GA-->>Dev: live URL in the run summary
```

No AWS access keys exist anywhere. GitHub proves its identity to AWS with a token that is valid for minutes, and the role only trusts **one repository on one branch**.

### 3. Page architecture: how the front end is put together

```mermaid
flowchart TB
    subgraph Page["index.html (single file)"]
        direction TB
        M[Markup: nav, hero, work, experience, stack, contact]
        C[Inline CSS: design tokens, light/dark themes, layout]
        J[Inline JS: one IIFE]
    end

    subgraph Vendor["js/ (vendored, versioned)"]
        G[gsap.min.js 3.12.5]
        ST[ScrollTrigger.min.js]
    end

    subgraph Assets["assets/"]
        P1[profile-cutout.webp]
        P2[profile.webp]
    end

    J --> RF["RippleField (Canvas2D)<br/>hero + contact panel"]
    J --> PT["Portrait renderer<br/>cutout / halftone"]
    J --> TH["Theme controller<br/>system + toggle + localStorage"]
    G --> TL["Timelines and tweens<br/>hero entrance, reveals, counters"]
    ST --> SC["Scroll-driven effects<br/>sheet stacking, timeline scrub, panel rise"]
    P1 --> PT
    TH -->|"theme change"| PT
    TH -->|"theme change"| RF
    J -.->|"reduced motion"| STATIC["Static, fully readable page"]
```

Everything animated is driven from a single script, and every moving part listens to the same theme controller, so a theme toggle repaints the canvases immediately.

## Design decisions

Each decision below records **what was chosen, what was rejected, and why**.

### D1. Static site on S3 + CloudFront, not a server or a platform

| | |
|---|---|
| **Chosen** | Private S3 bucket behind CloudFront. |
| **Rejected** | EC2/container hosting; Amplify/Netlify/Vercel; S3 static-website endpoint. |
| **Why** | A portfolio has no server-side logic, so any compute would be cost and attack surface for no benefit. I already run AWS in my day job and want the infrastructure itself to be part of the evidence. A website *endpoint* on S3 requires the bucket to be public; **Origin Access Control** keeps it private and lets CloudFront be the only way in. |
| **Trade-off** | More setup than clicking "deploy" on a platform. Mitigated by capturing it all as one CloudFormation template. |

### D2. Infrastructure as code with plain CloudFormation, not SAM, CDK or Terraform

| | |
|---|---|
| **Chosen** | One ~80-line `template.yaml`, deployed with `aws cloudformation deploy`. |
| **Rejected** | SAM (nothing serverless here to transform); CDK (a build toolchain for five resources); Terraform (extra state to manage). |
| **Why** | Five resources do not justify a framework. Plain CloudFormation has no tooling to install, is natively supported by the AWS CLI already on the build runner, and stays readable in a code review. |

### D3. Deploy with GitHub Actions and OIDC, not stored access keys

| | |
|---|---|
| **Chosen** | `push` to `main` triggers a workflow that assumes an IAM role through GitHub's OIDC provider. |
| **Rejected** | IAM user access keys stored as GitHub secrets; deploying by hand from a laptop. |
| **Why** | Long-lived keys leak, get forgotten and never rotate. OIDC issues credentials that expire in minutes and are scoped by a trust policy to `repo:bigcatego/portfolio:ref:refs/heads/main`. A fork or another branch cannot assume the role. |
| **Trade-off** | A one-time setup step (`github-oidc.yaml`). The provider is shared per AWS account, so the template has a `CreateOidcProvider` switch to reuse an existing one. |

### D4. No framework and no build step

| | |
|---|---|
| **Chosen** | Hand-written HTML, CSS and JavaScript in one file, with GSAP vendored. |
| **Rejected** | React/Next.js/Astro. |
| **Why** | The page has one screen of state (theme) and a lot of choreography. A framework would add a runtime and a build pipeline to solve problems this page does not have, and would put more JavaScript between the visitor and the first paint. Without a build step, **what is in the repo is exactly what is deployed**, which keeps the pipeline to "copy files". |
| **Trade-off** | No components or hot reload. Acceptable for a single page; the file is organised by section and commented. |

### D5. GSAP + ScrollTrigger for motion, with CSS doing what CSS can

| | |
|---|---|
| **Chosen** | GSAP for timelines and scroll-linked effects; CSS `position: sticky` for the stacking sheets; Canvas2D for the ripple field. |
| **Rejected** | CSS-only scroll animation; heavier 3D/WebGL libraries; a Lottie/video hero. |
| **Why** | Scroll-driven reveals and a scrubbed timeline need precise sequencing that GSAP does well and consistently across browsers. Where CSS is enough (the sticky stack), CSS is used, which is cheaper and smoother than JS-driven positioning. A 2D canvas of dots is enough to carry the concept and costs a fraction of WebGL. |

### D6. The "water" concept, instead of a template look

| | |
|---|---|
| **Chosen** | One idea — event → ripple — used in the hero, the contact panel, the diagrams and the portrait. A cool teal/ink palette with a warm paper tone. |
| **Rejected** | A cream-and-serif "personal brand" template; gradient blobs; stock illustrations. |
| **Why** | The work is real-time data. Making the page react to the pointer the way a pipeline reacts to an event says more than a description does, and a single coherent concept reads as designed rather than assembled. |

### D7. Self-host the animation library

| | |
|---|---|
| **Chosen** | `js/gsap.min.js` and `js/ScrollTrigger.min.js` in the repo, pinned to 3.12.5. |
| **Rejected** | Loading from a public CDN at runtime. |
| **Why** | No third-party dependency can break or change the page, one fewer DNS/TLS connection, and the cache policy is under my control. Fonts remain on Google Fonts as the one deliberate exception, because variable-font delivery is hard to match by hand. |

### D8. Theme-aware portrait: cutout in light, halftone in dark

| | |
|---|---|
| **Chosen** | Light mode shows a transparent, full-colour cutout. Dark mode renders the same cutout as halftone dots in the accent colour. |
| **Rejected** | A framed photo with its original background; a duotone tint; a pixelated version. |
| **Why** | These were prototyped side by side. The framed and duotone versions fought with the headline, because the name sits *over* the portrait and a dark tint made dark text unreadable. The cutout keeps the real photo and lets the type sit on top cleanly. Halftone echoes the dot grid and holds up on a dark background. The image decides how to render from the theme, so there is no switcher for visitors to think about. |

### D9. Cache policy: HTML always revalidates, assets cache long

| | |
|---|---|
| **Chosen** | `index.html`: `no-cache`. `js/`: 7 days. `assets/`: 30 days. CloudFront is invalidated on every deploy. |
| **Why** | The HTML is the only file that must update the moment I change it. Static files change rarely and benefit most from long caching. If an asset changes, give it a new filename. |

### D10. Privacy: no phone number, no email form, no tracking

| | |
|---|---|
| **Chosen** | A mailto link and a copy-address button; no phone number; no analytics scripts or cookies. |
| **Why** | A public page is scraped. Email is enough to start a conversation, there is nothing to consent to, and there is no backend to secure. |

### D11. Accessibility is a requirement, not a pass at the end

Reduced-motion users get a static page (not a broken one). Split-text headlines keep a full `aria-label` so screen readers do not hear letters. Interactive controls have visible focus rings and adequate touch targets. Colour pairs were chosen for contrast in both themes.

## Repository layout

```
portfolio/
├── index.html                  # The whole site: markup, CSS, JS
├── js/
│   ├── gsap.min.js             # GSAP 3.12.5 (vendored)
│   └── ScrollTrigger.min.js
├── assets/
│   ├── profile.webp            # Original photo
│   └── profile-cutout.webp     # Background removed (transparent)
├── template.yaml               # S3 + CloudFront + OAC + security headers
├── github-oidc.yaml            # One-time: lets GitHub Actions assume a deploy role
├── deploy.sh                   # Manual deploy, same steps as the workflow
├── .github/
│   └── workflows/
│       └── deploy.yml          # Deploy on push to main
└── README.md
```

## Run it locally

No install needed. Serve the folder (opening the file directly works for most of it, but a server avoids path quirks):

```bash
python3 -m http.server 8000
# open http://localhost:8000
```

To preview a theme, use your OS appearance setting or the toggle in the nav.

## Deploy

### One-time setup

**Prerequisites:** an AWS account, the AWS CLI configured with admin access, and this repo on GitHub as `bigcatego/portfolio`.

1. **Create the deploy role** (once per AWS account and repo):

   ```bash
   aws cloudformation deploy --stack-name portfolio-github-oidc \
     --template-file github-oidc.yaml --capabilities CAPABILITY_NAMED_IAM \
     --parameter-overrides GitHubRepo=bigcatego/portfolio CreateOidcProvider=false
   ```

   Use `CreateOidcProvider=false` if the account already has the GitHub OIDC provider (check with `aws iam list-open-id-connect-providers`), otherwise `true`.

2. **Read the role ARN:**

   ```bash
   aws cloudformation describe-stacks --stack-name portfolio-github-oidc \
     --query "Stacks[0].Outputs[?OutputKey=='RoleArn'].OutputValue" --output text
   ```

3. **Add two repository variables** in *Settings → Secrets and variables → Actions → Variables*:

   | Variable | Value |
   |---|---|
   | `AWS_ROLE_ARN` | the ARN from step 2 |
   | `AWS_REGION` | e.g. `eu-west-1` |

### Every deploy after that

```bash
git add .
git commit -m "Update portfolio"
git push origin main
```

The workflow creates or updates the stack, uploads the site, invalidates the cache and prints the live URL in the run summary. Pushes that only touch `*.md` files are skipped.

### Manual deploy (no GitHub)

```bash
./deploy.sh                          # default profile and region (eu-west-1)
STACK=portfolio-site AWS_REGION=eu-west-1 ./deploy.sh
```

### Using the custom domain

Replace `example.com` in this README once the domain is live. To serve the site from your own domain, add an ACM certificate (issued in `us-east-1`), the domain as a CloudFront alias, and a DNS record. This is not part of the template yet; see the [roadmap](#roadmap).

## Editing content

| To change | Edit |
|---|---|
| Headline, intro, projects, timeline, stack, contact | The matching section in `index.html` |
| Colours and themes | The `:root` design tokens at the top of the `<style>` block |
| Portrait | Replace `assets/profile.webp` and `assets/profile-cutout.webp` (keep the 1000 × 1039 ratio) |
| Cache lengths | The `aws s3` lines in `deploy.yml` and `deploy.sh` |

Convert a new photo to WebP and remove its background before committing it. Keep each image under ~100 KB.

## Accessibility and performance

- **Weight:** one HTML file (~55 KB), ~115 KB of vendored JavaScript, two images of ~65 KB each.
- **No layout shift:** images carry explicit `width` and `height`.
- **Off-screen work stops:** the canvases pause outside the viewport and when the tab is hidden.
- **Reduced motion:** honoured everywhere; canvases draw a single static frame.
- **Keyboard:** all controls are reachable and show a focus ring.
- **Verified at:** 1440 px and 390 px widths, light and dark, with no horizontal scroll and no console errors.

## Security

- The bucket blocks all public access and is readable only by this distribution (OAC with a `SourceArn` condition).
- Responses carry `Strict-Transport-Security`, `X-Content-Type-Options`, `X-Frame-Options: DENY` and a strict `Referrer-Policy`.
- HTTP is redirected to HTTPS.
- No secrets in the repo. Deployment uses short-lived OIDC credentials, and the role trusts only `bigcatego/portfolio` on `main`.
- Its permissions are limited to this stack, its bucket and CloudFront.

## Cost

A low-traffic portfolio is effectively free to cheap: a few hundred KB per visit through CloudFront's edge price class `PriceClass_100`, a few MB in S3, and no compute. Check the AWS Pricing Calculator for your own traffic.

## Troubleshooting

| Symptom | Likely cause and fix |
|---|---|
| `git push` asks for an HTTPS username | The remote is HTTPS. Switch it: `git remote set-url origin git@github.com:bigcatego/portfolio.git` |
| Actions fails with *Not authorized to perform sts:AssumeRoleWithWebIdentity* | Repo name or branch does not match the role trust. The repo must be `bigcatego/portfolio` and the branch `main`. |
| Actions fails at *Configure AWS credentials* | `AWS_ROLE_ARN` or `AWS_REGION` is missing. They are **Variables**, not Secrets. |
| `EntityAlreadyExists` for the OIDC provider | The account already has one. Re-run with `CreateOidcProvider=false`. |
| Site shows the old version | CloudFront is serving a cached copy. The workflow invalidates `/*`; wait a minute and hard-refresh. |
| `AccessDenied` XML from the CloudFront URL | The bucket policy has not propagated yet (a few minutes after first create), or `index.html` was not uploaded. |
| Fonts look different locally | Google Fonts failed to load. Check your network or ad blocker. |

## Roadmap

- [ ] Custom domain with ACM certificate and DNS record in the template
- [ ] Open Graph preview image for link sharing
- [ ] Favicon
- [ ] Lighthouse check as a gate in the workflow
- [ ] CV download once a suitable hosting path is set up

---

<div align="center">

**Harmony Mncube** · Data engineer · Johannesburg, South Africa
[Email](mailto:mncubeharmony@gmail.com) · [LinkedIn](https://linkedin.com/in/justbeingmrfresh) · [GitHub](https://github.com/bigcatego)

</div>
