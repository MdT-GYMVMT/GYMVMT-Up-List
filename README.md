# GYMVMT Up-List — no-login version

This version removes employee email/password accounts. Employees select FDA, Fitness Consultant, or Manager from a dropdown. Manager-only controls are protected by a shared manager PIN.

## Important security trade-off
Anyone with the public website link can choose FDA and record a walk-in. The manager PIN protects ranking, availability, and reset controls. This is a lightweight internal convenience tool, not high-security employee authentication. Share the link only with staff and do not use it for sensitive customer information.

## Update Supabase
1. Open your Supabase project → SQL Editor → New query.
2. Open `supabase_no_login_update.sql`, copy all contents and Run.
3. Change the default manager PIN. In SQL Editor, run the final commented example after replacing `9876` with a private PIN of your choice. Do not use `2468` after setup.

## Publish updated website
Use this updated `index.html` instead of the old one in your GitHub repository:
1. Open your GitHub repository.
2. Click `index.html` → pencil/Edit → replace all contents with this updated file, or upload this file and commit the change.
3. Wait for GitHub Pages to redeploy, then refresh the website.

The first time on a device, enter the Supabase Project URL and publishable key. Then select a role from the dropdown. Manager chooses Manager, enters the PIN and unlocks manager controls. FDA selects FDA to record walk-ins. Fitness Consultants can view rotation and history.

## Existing data
The migration keeps the existing ranking, availability and walk-in history. It adds a manager PIN hash. The default PIN is `2468` until you change it.
