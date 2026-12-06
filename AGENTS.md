# Project Instructions — PSSM Odisha Digital Infrastructure

## 1. Project Overview & Domain

- **Product:** Statewide digital platform for PSSM Odisha (`pssmodisha.com`) — featuring a district-wise meditation/pyramid center directory, event announcements, volunteer coordination, and admin/coordinator workflows.
- **Tech Stack:** Next.js (App Router, TypeScript), Tailwind CSS, Supabase (PostgreSQL, Auth, Row-Level Security, Edge Functions), hosted on Vercel.
- **Core Goal:** Build a fast, mobile-first, reliable platform that works smoothly even on patchy mobile data across Odisha, starting with a clean, verifiable MVP.

## 2. Standard Commands

- **Install dependencies:** `npm install`
- **Local dev server:** `npm run dev`
- **Production build check:** `npm run build`
- **Lint check:** `npm run lint`

## 3. Beginner Co-Pilot Workflow

- **Plan first:** Before creating or modifying multiple files, show a 3–5 bullet implementation plan and wait for my approval.
- **Build in vertical slices:** Finish and test one complete feature at a time (e.g., Centers Directory -> District Filter -> Coordinator Auth -> Admin Submission Form) rather than generating half-finished pages.
- **Explain the "Why":** After code changes, explain in plain English what changed, why it matters, and exact steps to test it locally.
- **Unpack new concepts:** Define unfamiliar Next.js or Supabase terms (Server Components, Server Actions, Middleware, RLS policies) in one clear sentence when introducing them.

## 4. Architecture, UI & Performance Standards

- **Server-first data fetching:** Fetch public directory and event data in React Server Components for fast initial page loads and strong SEO. Use `'use client'` only for interactive search, district filters, and forms.
- **Mobile-first & lightweight:** Most visitors will open the site on budget Android phones over 4G. Keep bundles small, optimize images via `next/image`, and test layouts at `360px` mobile width first.
- **Odia & English readiness:** Keep UI copy clean and avoid hardcoding strings deeply inside logic so Odia (`ଓଡ଼ିଆ`) translations or bilingual center names/addresses can be added cleanly.
- **Clear states:** Every database fetch and form submission must handle loading, empty results (e.g., "No centers listed in this district yet"), and error states gracefully.

## 5. Supabase Schema, Roles & Security Rules

- **Role-based access:** Design around three clear access levels:
  1. **Public Visitors:** Read-only access to approved centers, events, and contact info.
  2. **District/Center Coordinators:** Authenticated users who can submit or update their assigned center's details and local events.
  3. **State Admins:** Full approval and moderation access across all districts.
- **Strict Row-Level Security (RLS):** Enable RLS on every Supabase table. Write explicit SQL policies enforcing that unapproved submissions stay hidden from public queries until verified by an admin.
- **SQL migrations:** Provide clean, copy-pasteable SQL scripts whenever creating or altering tables, indexes, or RLS policies.
- **Protect secrets:** Only `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` may be exposed to the browser. Keep `SUPABASE_SERVICE_ROLE_KEY` strictly server-side in `.env.local` and verify `.env*` is in `.gitignore`.

## 6. Pre-Deploy Verification

- Run `npm run build` before wrapping up major features to catch TypeScript, linting, or Next.js build errors before pushing to Vercel.
