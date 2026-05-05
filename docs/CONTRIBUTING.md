# Contributing to VZU Circuit Hack

Thanks for your interest in contributing. This guide covers how to
report bugs, suggest features, and submit pull requests.

## Code of conduct

Be respectful. We're all here to make a great FiveM ecosystem better.

## Reporting bugs

### Before opening an issue

1. Search [existing issues](https://github.com/vizuugit/vzu_circuit_hack/issues)
   — your bug may already be reported.
2. Check [TROUBLESHOOTING.md](TROUBLESHOOTING.md) — many common issues
   are covered there.
3. Verify you're on the latest version (`git pull origin main`).
4. Reproduce in isolation — disable other resources, confirm the bug
   still occurs.

### Bug report template

```markdown
## Description
[Clear, concise description of the bug]

## Steps to reproduce
1. [First step]
2. [Second step]
3. [Bug occurs]

## Expected behavior
[What should happen]

## Actual behavior
[What actually happens]

## Environment
- FXServer build: [e.g., 7290]
- Game build:    [e.g., b2944]
- Frameworks:    [Qbox / QBCore / ESX / standalone]
- VZU Circuit Hack version: [e.g., 2.0.0]
- Other relevant resources: [list]

## Logs
[F8 console output, server console output if relevant]

## Config
[Relevant `shared/config.lua` excerpts; redact anything sensitive]

## Screenshots / video
[Attach if visual]
```

## Suggesting features

### Before opening a feature request

1. Check [existing feature issues](https://github.com/vizuugit/vzu_circuit_hack/issues?q=is%3Aissue+label%3Afeature).
2. Consider whether it fits the **scope of the FREE version**, or
   whether it belongs in the planned PRO release (themed variants,
   camera system, etc.).
3. Lean toward simplicity. The bar for adding code to the free
   product is high — does the feature serve the median server owner?

### Feature request template

```markdown
## Use case
[What problem are you solving? Why does this matter to your server?]

## Proposed solution
[How would you like to see this implemented?]

## Alternatives considered
[Other approaches you thought about and why you rejected them]

## Additional context
[Mockups, links to similar implementations, etc.]
```

## Pull requests

### Before submitting

1. **Open an issue first.** Discuss the change before coding.
2. Fork the repo.
3. Create a feature branch: `git checkout -b feature/my-feature`.
4. Match the existing code style (see below).
5. Test thoroughly (see Testing).
6. Update documentation if behaviour or surface changes.

### Code style

#### Lua

- 4-space indentation
- `local` for everything that doesn't need to be public
- `snake_case` for locals; `PascalCase` for functions exposed via the
  global `VZUCircuitHack.*` table
- Functions under 50 lines when possible — extract helpers when not
- Comments explain *why*, never *what*

```lua
-- Good
local function getPlayerStats(source)
    local stats = playerStats[source]
    if not stats then return defaultStats() end
    return stats
end
```

#### TypeScript

- Match the existing tsconfig (strict mode)
- 2-space indentation
- Functional components with hooks
- No `any` — use proper types
- Tailwind first; custom CSS only when Tailwind can't express it

```tsx
interface CircuitTileProps {
  tile: Tile;
  onClick: () => void;
}

export function CircuitTile({ tile, onClick }: CircuitTileProps) {
  return (
    <div className="aspect-square bg-vzu-surface" onClick={onClick}>
      {/* ... */}
    </div>
  );
}
```

#### Markdown

- `#` top-level, `##` sections, `###` subsections
- Code blocks must specify language: ` ```lua `, ` ```tsx `, ` ```bash `
- Internal links: relative paths (`[API.md](API.md)`), not absolute URLs
- Lines under ~120 chars when reasonable

### Testing

#### Manual smoke test

Before submitting a PR, verify:

- [ ] `/circuithack easy`, `medium`, `hard` all open and complete
- [ ] UI is in English by default
- [ ] Tablet animation plays
- [ ] All 6 sounds play
- [ ] Cooldown blocks a second attempt
- [ ] `/vzutest atm`, `/vzutest lockpick`, `/vzutest door`,
      `/vzutest pc <tier>`, `/vzutest safe <tier>` all work end-to-end

#### Generator smoke test

```
/circuithackbench
```

Should print:

```
[VZU/CircuitHack/bench] easy   inRange=300/300  pre-solved=0
[VZU/CircuitHack/bench] medium inRange=300/300  pre-solved=0
[VZU/CircuitHack/bench] hard   inRange=300/300  pre-solved=0
```

A PR shouldn't merge if `inRange` < 290 or any `pre-solved` is non-zero.

### PR description template

```markdown
## Description
[What does this PR do?]

## Related issue
Closes #[issue number]

## Type of change
- [ ] Bug fix
- [ ] New feature
- [ ] Breaking change
- [ ] Documentation update
- [ ] Performance improvement
- [ ] Refactor

## Testing
[How did you test this? Which scenarios did you verify?]

## Checklist
- [ ] Code follows the project style guide
- [ ] Self-review completed
- [ ] Documentation updated (if behaviour or surface changed)
- [ ] Manually tested
- [ ] No new console errors in F8 or server console
- [ ] `/circuithackbench` still 300/300 if you touched the generator
```

## Development setup

### Local server

See [INSTALL.md](INSTALL.md) for general setup.

For development you typically want a private dev server so
`nui_devtools` works:

```cfg
# misc.cfg
set sv_master1 ""    # mark server private — unlocks nui_devtools
```

### NUI development

```bash
cd nui
npm install
npm run dev    # rebuilds on save (Vite dev mode)
# OR
npm run build  # production build, outputs to nui/dist/
```

You'll likely want one terminal running `npm run dev` and another
restarting the resource on Lua-side changes:

```
restart vzu_circuit_hack
```

The NUI bundle is hot-rebuilt on save by Vite, but FiveM caches the
compiled bundle. Restart the resource to force a fresh load.

### Lua development

[Sumneko Lua](https://marketplace.visualstudio.com/items?itemName=sumneko.lua)
+ [cfx-lua intellisense](https://github.com/overextended/cfxlua-vscode)
in VS Code is the recommended setup.

### Diagnosing without `nui_devtools`

The `useSound` hook mirrors every `[VZU SFX]` log line back to the F8
client console as `[VZU/SFX/log] [VZU SFX] ...`. Same for the submit
pipeline (`[VZU/CircuitHack/client] submit received...`,
`validate result...`, etc.). You can diagnose most cross-resource and
audio issues from F8 alone, without enabling devtools.

## Localisation contributions

To add a new language:

1. Copy `shared/locales/en.lua` to `shared/locales/<your-code>.lua`.
2. Translate every string value (do NOT change the keys).
3. Test with `Config.Locale = '<your-code>'`.
4. Submit a PR.

The full strings table is shipped to the NUI on every `open` — locale
changes take effect on the next `restart`, no NUI rebuild needed.

## Theme contributions (PRO)

Theme variants belong in the upcoming PRO release, not the free
version. To suggest one:

1. Open an issue tagged `theme-suggestion`.
2. Provide:
   - Colour palette (hex codes)
   - Aesthetic reference (image, mockup)
   - Use-case description (what server type would use this?)

## Documentation contributions

Docs improvements are **always welcome**:
- Fix typos
- Improve clarity
- Add examples
- Translate
- Fix broken links

Docs PRs don't need runtime testing — just preview the rendered
markdown locally.

## License

By contributing, you agree your contributions will be licensed under
the MIT License (see [LICENSE.txt](../LICENSE.txt)).

## Acknowledgements

Contributors are credited in release notes and (when established) in
a `CONTRIBUTORS.md` file.

## Questions?

- **GitHub Issues:** Bug reports and feature requests at [github.com/vizuugit/vzu_circuit_hack/issues](https://github.com/vizuugit/vzu_circuit_hack/issues)
- **Email:** vizuu3d@gmail.com (security disclosures + commercial inquiries — do NOT open public issues for security bugs)
- **Twitter/X:** [@vizuu3d](https://twitter.com/vizuu3d) for updates
- **Discord:** Coming soon
