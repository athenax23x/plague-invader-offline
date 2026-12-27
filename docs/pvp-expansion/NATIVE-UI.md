# Permanent UI rules and Build 19.1 visibility

## All future features

Inspect the actual owning screen and FairyGUI package before placing controls. Reuse matching native templates, fonts, outlines, icons, click feedback, sounds, pressed and disabled states. Check the neighboring controls for consistent visual priority and spacing. Use fresh handlers and ensure one tap triggers one action. Record the package/item and placement rationale per new control.

Place actions beside the feature they affect. Use an existing settings group or a dedicated native submenu if space is tight. Reserve layout space using anchors, safe areas and the parent's layout. No floating debug panels, ad hoc text rectangles, overlapping touch areas or buttons inserted into leftover gaps. No extra permanent combat toolbar. If a native match is unavailable, report the gap before introducing substitute UI.

Check tall Android and 16:9 portrait layouts, safe insets, localization, long names, disabled states, close and reopen, tiny available space and rapid taps. Compare before/after views. Verify both faction badges including four Reconstructors, timer, hero bars, portraits, placement, target input, ultimate drag, speed and Skip. Record Android as unverified without device evidence.

## Tactical Arena only · Approved A + B + C + D

Keep Behemoth and Mecha gameplay intact. No relocation to support positions. Do not resize heroes or ordinary summons. Preserve combat coordinates, collision, targeting, selection geometry, reach, damage, timing and AI.

- **Visual scale.** Default Behemoth 75%, Mecha 85%, heroes 100%. Offer independent native size controls in Tactical Arena settings, including original 100% and reset to defaults. Persist preferences separately from transient scene state. Start old saves safely. Apply once to a verified render-only child relative to the captured original scale. Preserve feet, effect attachment points and animation. Avoid cumulative scaling or shared prefab changes.
- **Occlusion.** Check overlap in camera space and verify the large model is nearer than the obscured hero. Evaluate both teams independently. Proposed opacity targets are 100% clear, 60% for one hidden hero, 35% for multiple and 20% when a hidden hero is selected. Selected takes precedence. Smooth transitions and use hysteresis to avoid flicker. Affect only the obstructing instance. Preserve native material properties, transparency order and skill telegraphs. Verify shader support and isolate any material copies.
- **Hero priority.** Reveal obscured silhouettes or outlines in team colors. Preserve HP, energy, selection and targeting cues over large models. Indicators never consume taps. Avoid exposing hidden enemies or revealing private target information.
- **Camera.** Ease outward slightly only when needed for a summon or crowd. Keep all active heroes inside playable safe bounds. Clamp movement, avoid repeated zoom pulses, and never interrupt player aiming. Recalculate projections for dragging. Restore framing gradually after obstruction clears.
- **Lifecycle.** Capture original state and restore scale, materials, camera and overlays on exit, death, despawn, pooled reuse, Skip, mode switch, next round, error and subsequent PvE. Retain only preferences. If a capability cannot be implemented safely, isolate the effect and report the exact blocker. Never fake it by moving actors or hiding a summon.

## Evidence

Repeat the same fight with visual changes off and on, fixed seed and identical simulation-tick inputs. Compare actions, damage, winner and timing. Capture isolated and stacked obstruction, selected hero, unobstructed crossing, both large units, ultimate, 1v5, manual aiming, original size, rollback and re-entry. Check frame pacing and material growth. A simulator pass cannot verify Android rendering.
