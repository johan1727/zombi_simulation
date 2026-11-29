# PANDEMIA · Último Convoy

This folder contains the Roblox cooperative outbreak game built with Rojo. The browser version at the repository root remains the design and behavior reference.

## Why this is a port

The current game is a TypeScript/Three.js browser game. Roblox runs Luau and renders through Roblox Studio, so Rojo cannot convert the existing renderer or scripts. The reusable design is the deterministic simulation boundary in `src/sim/`; it needs a Luau implementation, while the Three.js renderer, browser UI, and WebSocket relay need Roblox-native replacements.

## Prototype scope

- One Roblox server hosts a shared outbreak for up to four players, with one player per role: police, paramedic, megaphone, and worker. Players can switch to a vacant role from the role menu. An occupied role can only be controlled by its owner. Set the place maximum to four in Creator Dashboard. Roblox can run additional server instances for other groups.
- The server owns the outbreak, infection state, orders, abilities, match scoring, progression rewards, and daily mission progress. Clients draw the overhead camera, responsive HUD, and tactical minimap with role, extraction, and infected markers; the HUD explains the assigned role and controls in Spanish and shows ability cooldowns and the current round modifier. Clients send bounded orders through remotes and can open Roblox's friend-invite prompt. Cosmetic effects are rendered locally so one player's cosmetic does not change the shared agents for everyone.
- The game creates a small block city, 120 low-poly citizens, a patient zero, infection and zombie movement, and four role abilities. All characters now have articulated heads, torsos, arms, and legs, dark pants, and local walk cycles; the police, medic, megaphone, and worker agents also have role-specific accessories. The city uses a stylized dusk palette, layered rooflines, lit windows, street markings, sidewalks, trees, lamps, parked low-poly emergency and civilian cars, and role markers built from lightweight Roblox parts. The art is generated natively from Roblox Parts so the place has no runtime dependency on third-party asset IDs.
- Five-minute matches conclude with a result and personal XP reward, then restart after a short intermission. The convoy opens for the final 90 seconds. Healthy and incubating civilians move toward it. The base rescue targets for a team of four are 12, 18, and 24. Smaller crews have a lower quota. If a player leaves mid-round, the quota may decrease, and late arrivals keep the existing quota. Once the rescue target is met, a majority may vote to leave early. At the deadline the convoy leaves automatically if the target was met. Otherwise the evacuation fails. If the number of rescuable and rescued civilians falls below the target, defeat is immediate. A 10 Hz server simulation owns infection, movement orders, role abilities, and match scoring. The modifier rotates between a slower outbreak, a zombie wave, and faster civilian panic. Zombie speed adapts down when fewer than four players are present.
- Each fresh server starts in a separate 3D briefing room outside the city. A four-step, role-aware tutorial explains the objective, movement, abilities, extraction, and progression; players can reopen it from the HUD. Players can view the city before joining a 20-second safe-practice window; citizens and infection remain frozen during practice, and practice abilities do not progress daily missions. Players can mark themselves ready to begin after everyone in the server is ready, or the round starts automatically when the countdown ends. The briefing room is part of the same place, not a second Roblox place.
- During briefing and between rounds, players vote as a team for Recruit, Survival, or Nightmare difficulty. The selected mode changes infection incubation time, zombie speed, the defeat threshold, and XP rewards; server-side validation ignores unknown votes and limits vote spam.
- Rounds rotate among three zones: Centro Neblina, Distrito de Cuarentena, and Zona de Evacuación. Each rotates the city, changes its palette/fog/light and extraction, activates a unique triage hub, quarantine checkpoint, or evacuation camp, selects a different route network, and places infected-only roadblocks at different intersections. The roadblocks alter zombie traffic while leaving civilian and agent movement open. The zones share the base street grid and buildings rather than separate authored maps.
- Server analytics track session joins, role assignment, round starts/finishes, and wins. Roblox only records these events for published games, so Studio does not provide analytics validation; check the Creator Dashboard after launch.
- Free progression awards XP, levels, non-paid cosmetic tokens, rescue/team-score records, three UTC daily missions, a weekly three-win challenge, five one-time achievements, and a monthly 10-tier free reward track. Reaching levels 5 and 10 unlocks local-only cosmetic outlines. Progress is stored in Roblox DataStore `PandemiaPlayerData_v1`; Studio tests need API Services enabled for the place, and published servers need DataStore access. If persistence is unavailable, the match still runs, but progress stays in that server session.
- This first slice is cooperative. The original same-seed head-to-head duel, larger population, richer citizen AI, buildings/interiors, and polished art remain to be ported.
- Do not assume the browser target of 800–1,000 citizens at 30 ticks per second is a safe Roblox target. Profile before scaling; this prototype starts at 120 citizens and a 10 Hz simulation.

## Tests

Run `luau tests/convoy.luau` with the Luau CLI to check the convoy rules. Use `tests/studio-smoke.luau` as the Studio RunScript smoke for the Roblox place. Finish with interactive tests for mobile controls, multiple players, and persistence.

## Development loop

1. Install Roblox Studio and the Rojo Studio plugin.
2. From this directory, run `rojo serve`.
3. In Studio, open a place, select the Rojo plugin, and connect to the local server.
4. To make a standalone place file, run `rojo build -o pandemia.rbxlx`, then open that file in Studio.
5. In Creator Dashboard, confirm the four-player server limit, complete the content questionnaire accurately, upload the icon and thumbnail from the workspace outputs, and release the experience when the account meets Roblox's current requirements.

The project pins Rojo in `rokit.toml`. A copy of Rojo 7.7.1 and its plugin are in the parent workspace's `work/tools/rojo-7.7.1/` for this environment; they are not committed to the repository.

## Port sequence

1. Playtest this cooperative game in Studio with one, two, and four clients, then tune the controls and outbreak pace.
2. Port the remaining simulation rules, then build the same-seed head-to-head mode.
3. Replace individual procedural props with imported meshes only where they improve clarity or performance, and continue tuning touch controls. Roblox Studio supports `.fbx`, `.gltf`, and `.obj` mesh imports; inspect all third-party models before using them.
4. Profile Roblox servers and clients before increasing population or simulation frequency.
5. Profile a multi-client test and verify DataStore persistence in a private published test before public release.
6. Add the cosmetic pass only after the experience and pass exist in Creator Dashboard and `PaintPassId` is set.

## Current verification

`luau-compile` compiles the five gameplay scripts and the smoke harness. Rojo builds `outputs/PANDEMIA-ROBLOX-FINAL.rbxlx`. The Studio CLI smoke harness starts the server script and checks the 124 agent/civilian roots, remotes, client HUD wiring, practice phase, map landmarks and infected roadblock routing, difficulty voting, and Analytics instrumentation. It substitutes a no-op progression module because an unpublished local place cannot access DataStore. This does not verify DataStore, visual Play, interactive votes, or multiple clients. The briefing-room and difficulty-vote changes compiled, but have not yet been exercised in a Studio Play session.

From the project root, rerun the Studio smoke harness with:

```sh
/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio --task RunScript --localPlaceFile outputs/PANDEMIA-ROBLOX-FINAL.rbxlx --runScriptFile work/pandemia-roblox-smoke.luau --outputFile outputs/PANDEMIA-SMOKE-CLI.log --quitAfterExecution
```

## Monetization guardrails

- Keep survival, agent abilities, and match outcomes independent of Robux purchases.
- The local token shop sells two fixed-price cosmetic outlines: Circuito for 40 earned tokens and Neón for 80. They do not affect the simulation or other players' view.
- The first shop item is a one-time cosmetic pass for a personal glowing outline on the player's role agent. The effect is local to the buyer's screen, so it does not alter the shared agent for other players. Its ID is `PaintPassId` in `src/shared/Config.luau` and is `0` until a pass is created in Creator Dashboard.
- Before the pass can charge Robux, publish an experience, create the pass in Creator Dashboard, set its ID in the config, and set its price there. The purchase prompt is disabled while the ID is `0`.
- Do not sell paid random rewards. Roblox has additional rules for randomized virtual items and regional eligibility.
- Game pass ownership is checked by the server with `UserOwnsGamePassAsync`; the prompt result is also handled on the server.
- Add subscriptions only after there is a durable monthly benefit and enough retention to justify one.

The in-game cosmetic pass remains disabled while `PaintPassId` is `0`. Publishing, creating the pass, setting its price, uploading store art, completing the content questionnaire, and live purchase checks require the creator's Roblox account and the current Creator Dashboard requirements.
