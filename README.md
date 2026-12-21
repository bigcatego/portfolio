# Harmony Mncube, data engineer portfolio

My personal site: a single page covering my work, experience, stack and contact details.

**Live:** https://d28j18awjnjaet.cloudfront.net

## Architecture

![Portfolio architecture](portfolio-architecture.svg)

- A static site in a private S3 bucket, served through CloudFront.
- A push to `main` deploys it with GitHub Actions, using OIDC so no AWS keys are stored.
- Infrastructure is defined in CloudFormation.

## About the site

- Plain HTML, CSS and JavaScript with GSAP for animation. No framework or build step.
- Light and dark themes, with reduced-motion support.
- Fonts are Outfit and Inter from Google Fonts.
- No analytics, cookies or contact form.

## Featured projects

- [Geo-campaign pipeline](https://github.com/bigcatego/geo-campaign)
- [Nail, lash and hair studio website](https://github.com/bigcatego/phethies-beauty-website)

## Planned features

- [ ] Downloadable CV
- [ ] Custom domain
- [ ] Link preview image for sharing
- [ ] Favicon
- [ ] Lighthouse check before deploying
