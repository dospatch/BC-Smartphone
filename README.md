# BC-Smartphone

Custom BC Gaming smartphone replacement for FiveM. V1.2 targets QBCore and uses oxmysql, ox_lib, ox_inventory, and NUI.

## Included in V1
- Custom BC Gaming phone shell and home screen
- `/phone` command and configurable key mapping
- Unique phone-number assignment for characters with no existing QBCore phone number; existing numbers are preserved
- In-hand phone prop and pull-out/put-away animation when opening and closing
- ox_inventory item-use export for opening the phone directly from inventory
- Phone item requirement through ox_inventory
- QBCore character phone number display
- SMS between online players with persisted message history
- Saved contacts
- Basic call signaling (ring, answer, hang up)
- GPS waypoint from coordinates
- Camera capture through optional `screenshot-basic`, persisted per character in SQL (up to 30 photos)
- Saved notification preference
- Call ring timeout, busy handling, cancellation, and disconnect cleanup
- Persistent wallpaper and ringtone settings
- Job-routed police, EMS, mechanic, and taxi service requests
- SQL schema and configuration

## Dependencies
Required and started before this resource:
- `qb-core`
- `ox_lib`
- `oxmysql`
- `ox_inventory`
- `pma-voice` (for live two-way phone calls; start it before `bc-smartphone`)

Optional:
- `screenshot-basic` for camera capture

This resource is a replacement UI/resource. Stop your existing phone resource before starting `bc-smartphone` to avoid two phone UIs and conflicting key mappings.

## Installation
1. Copy the `bc-smartphone` folder into your server's resources folder.
2. Import `sql/install.sql` into the server database.
3. Confirm the phone item exists in ox_inventory. A basic item definition is:
   ```lua
   ['phone'] = {
       label = 'Phone',
       weight = 190,
       stack = false,
       close = true,
       description = 'A BC smartphone',
       client = { export = 'bc-smartphone.usePhone' }
   },
   ```
4. Add the following to `server.cfg` after dependencies:
   ```cfg
   ensure oxmysql
   ensure ox_lib
   ensure qb-core
   ensure ox_inventory
   ensure pma-voice
   ensure bc-smartphone
   ```
5. Configure `shared/config.lua`.
6. Restart the server and use `/phone` or the configured key.

## Important integration notes
- Live phone calls use the existing pma-voice call channel. The server assigns both players to the same private call channel when a call is answered and removes them when it ends, times out, or a player disconnects. Set `Config.UsePmaVoice = false` only if you intentionally want signaling-only calls.
- Marketplace is a UI placeholder in V1. Listings, escrow, inventory exchange, and payments should be wired to your actual economy and inventory setup before enabling transactions.
- Banking is intentionally not exposed in V1; account transfers must be integrated against the server's authoritative banking resource.
- The service request system stores the request and notifies online members of the configured job. A staff-facing request management UI is a planned follow-up.
- The camera requires `screenshot-basic`; captured data-URI images are stored in the `bc_phone_photos` SQL table (up to 30 photos per character). This increases database storage use; back up the table with the rest of your database.
- If `players.charinfo.phone` is empty, BC-Smartphone assigns a unique seven-digit number and saves it back to the QBCore `players.charinfo` JSON. Existing character numbers are preserved.
- For inventory interaction, add `client = { export = 'bc-smartphone.usePhone' }` to the existing `phone` item definition in ox_inventory. Do not create a duplicate item entry.

## Security
All player-owned contact/settings queries are scoped to the server's citizen ID. Messages are validated and stored server-side. Never trust client-provided money, inventory, or job permissions when adding marketplace or banking integrations.

## Next integration pass
1. Confirm the server's exact phone number format and existing phone resource to disable.
2. Bridge call audio through the installed voice resource.
3. Add Marketplace listing lifecycle and inventory-safe transfers.
4. Add service request staff inbox and dispatch actions.
5. Persist camera images using a configured image upload provider.
6. Add app-level permissions and notifications.
