# skill-optimize corpus

Corpus data is project-scoped. Each skill that uses `skill-optimize` gets its own
subdirectory here, populated by `mine-heldout.sh <skill>`.

## Layout

```text
corpus/<skill>/
  ledger.md          — accepted-edit audit trail (round, pass-rate, mining-revision, date)
  retain.cfg         — K=<rounds> retention window (default K=5)
  heldout/           — held-out items: mined from test suite, not committed
    .gitkeep
  candidates/        — per-round scoring artifacts
    .gitkeep
  dev/               — dev items: hand-crafted items for early development
    item-01/
      input.md
      oracle.swift
```

## Bootstrapping a new skill corpus

```bash
# 1. Create the directory structure
mkdir -p corpus/<skill>/{heldout,candidates,dev}
touch corpus/<skill>/heldout/.gitkeep corpus/<skill>/candidates/.gitkeep

# 2. Write ledger.md header
cat > corpus/<skill>/ledger.md << 'EOF'
# skill-optimize corpus ledger — <skill>

| Round | Accepted edit | Held-out pass-rate | Mining revision | Date |
|---|---|---|---|---|
EOF

# 3. Set retention window (optional; default K=5)
echo 'K=5' > corpus/<skill>/retain.cfg

# 4. Mine held-out items from the test suite
/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/mine-heldout.sh" <skill>
```
