---
name: validate-break-hours
description: Verify St. Olaf break hours against official sources and update the affected hours data when justified.
---

Use the Registrar’s academic calendar to identify candidate dates. Search by academic year, dates, venue and terms such as Thanksgiving, winter break, Christmas, reading days and finals. Open the dated notice on the [Current Students break page](https://wp.stolaf.edu/current-students/breaks/), the venue’s official site or its operator’s site (such as Bon Appétit). Respect access and crawl restrictions.

When one venue posts special hours, check related venues in `data/building-hours/` for the same period. Record the source link, date checked, effective dates and exact hours for each affected service. List relevant sources skipped or unavailable and why.

Distinguish regular hours from dated exceptions, building access from individual services, and explicit closure from missing information. Hold changes with stale, conflicting or unclear evidence. Continue with independently verified venues.

Compare findings with current data and open PRs. Update only the owning YAML or operator overrides; see AGENTS.md under Dining Hours for Stav and Cage. Group related updates when practical. Keep the data PR focused on justified changes and their evidence. Use `mise run validate-data` and rely on existing CI.
