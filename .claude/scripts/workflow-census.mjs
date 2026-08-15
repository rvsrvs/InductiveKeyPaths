// workflow-census.mjs — AST census of .claude/workflows/*.js
//
// Counts host primitives (phase/agent/parallel/pipeline/log), control flow, deterministic
// member-call sites, regex literals, and locally-declared helper functions. Replaces the
// grep-based census that mis-reported the primitive set — see
// HarnessRefactoring/recommendations/A-workflows-orchestrate.md and
// HarnessRefactoring/audit/03-corrected-facts.md (C1).
// grep -c counts lines, not occurrences; this does not.
//
// acorn is not vendored, and ESM resolves imports relative to the *script's* location, so copy the
// script into a scratch dir that has acorn installed and pass the workflow dir explicitly:
//   mkdir -p /tmp/census && cd /tmp/census && npm i acorn acorn-walk
//   cp <repo>/.claude/scripts/workflow-census.mjs . && node workflow-census.mjs <repo>/.claude/workflows
//
// The workflow directory defaults to ../workflows relative to this file; argv[2] overrides it.

import * as acorn from 'acorn'
import * as walk from 'acorn-walk'
import { readFileSync, readdirSync } from 'node:fs'
import { join, basename, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const dir = process.argv[2] ?? join(dirname(fileURLToPath(import.meta.url)), '..', 'workflows')
const files = readdirSync(dir).filter(f => f.endsWith('.js')).sort()

const HOOKS = ['phase', 'agent', 'parallel', 'pipeline', 'log', 'complete', 'workflow', 'fragment']
const perFile = {}
const totals = {}
const bump = (f, k, n = 1) => { perFile[f][k] = (perFile[f][k] ?? 0) + n; totals[k] = (totals[k] ?? 0) + n }

// track: locally-declared function names (so we can separate host primitives from helpers)
for (const file of files) {
  const src = readFileSync(join(dir, file), 'utf8')
  const f = basename(file, '.js')
  perFile[f] = {}
  let ast
  try { ast = acorn.parse(src, { ecmaVersion: 'latest', sourceType: 'module', allowReturnOutsideFunction: true, allowAwaitOutsideFunction: true }) }
  catch (e) { perFile[f].PARSE_ERROR = e.message; continue }

  const localFns = new Set()
  walk.simple(ast, {
    FunctionDeclaration(n) { if (n.id) localFns.add(n.id.name) },
    VariableDeclarator(n) {
      if (n.id?.type === 'Identifier' && (n.init?.type === 'ArrowFunctionExpression' || n.init?.type === 'FunctionExpression')) localFns.add(n.id.name)
    },
  })
  perFile[f]._localFns = [...localFns]

  walk.simple(ast, {
    CallExpression(n) {
      if (n.callee.type !== 'Identifier') return
      const name = n.callee.name
      if (localFns.has(name)) { bump(f, 'helperCall:' + name); return }
      if (HOOKS.includes(name)) bump(f, name)
      else bump(f, 'otherCall:' + name)
    },
    IfStatement() { bump(f, 'if') },
    ConditionalExpression() { bump(f, 'ternary') },
    SwitchCase(n) { if (n.test) bump(f, 'switchCase') },
    ForStatement() { bump(f, 'for') },
    ForOfStatement() { bump(f, 'forOf') },
    ForInStatement() { bump(f, 'forIn') },
    ReturnStatement() { bump(f, 'return') },
    LogicalExpression(n) { if (n.operator === '??') bump(f, 'nullish??') },
  })

  // top-level returns = terminal form
  let topReturns = 0
  for (const node of ast.body) if (node.type === 'ReturnStatement') topReturns++
  perFile[f].topLevelReturn = topReturns
  totals.topLevelReturn = (totals.topLevelReturn ?? 0) + topReturns

  // deterministic string/array ops (member calls)
  const DET = new Set(['test', 'match', 'matchAll', 'split', 'filter', 'some', 'every', 'startsWith', 'endsWith', 'includes', 'replace', 'trim', 'map', 'sort', 'reduce', 'find', 'join', 'slice'])
  walk.simple(ast, {
    CallExpression(n) {
      if (n.callee.type === 'MemberExpression' && n.callee.property.type === 'Identifier' && DET.has(n.callee.property.name)) bump(f, 'det:' + n.callee.property.name)
    },
    // acorn has no RegExpLiteral node type — a regex is a Literal carrying a `regex` property.
    Literal(n) { if (n.regex) bump(f, 'regexLiteral') },
    NewExpression(n) { if (n.callee.type === 'Identifier' && n.callee.name === 'RegExp') bump(f, 'regexLiteral') },
  })
}

const hookRow = f => HOOKS.map(h => `${h}=${perFile[f][h] ?? 0}`).join(' ')
console.log('=== per-file host primitives ===')
for (const f of files.map(x => basename(x, '.js'))) console.log(f.padEnd(24), hookRow(f), '| topReturn=' + perFile[f].topLevelReturn)

console.log('\n=== totals: host primitives ===')
for (const h of HOOKS) console.log(h.padEnd(12), totals[h] ?? 0, '  files:', files.map(x => basename(x, '.js')).filter(f => (perFile[f][h] ?? 0) > 0).length)

console.log('\n=== control flow ===')
for (const k of ['if', 'ternary', 'switchCase', 'for', 'forOf', 'forIn', 'return', 'topLevelReturn', 'nullish??', 'regexLiteral'])
  console.log(k.padEnd(16), totals[k] ?? 0)

console.log('\n=== deterministic member ops (total ' + Object.entries(totals).filter(([k]) => k.startsWith('det:')).reduce((a, [, v]) => a + v, 0) + ') ===')
console.log(Object.entries(totals).filter(([k]) => k.startsWith('det:')).sort((a, b) => b[1] - a[1]).map(([k, v]) => k.slice(4) + '=' + v).join(' '))

// per-file eviction status — the row a step's "done when" greps: `<name> regex=0 det=0` means clean
console.log('\n=== per-file eviction status (regex literals, deterministic member ops) ===')
for (const f of files.map(x => basename(x, '.js'))) {
  const det = Object.entries(perFile[f]).filter(([k]) => k.startsWith('det:')).reduce((a, [, v]) => a + v, 0)
  console.log(f.padEnd(24), 'regex=' + (perFile[f].regexLiteral ?? 0), 'det=' + det)
}

console.log('\n=== helper functions defined locally, and their call counts ===')
for (const f of files.map(x => basename(x, '.js'))) {
  const helpers = Object.entries(perFile[f]).filter(([k]) => k.startsWith('helperCall:'))
  if (perFile[f]._localFns.length) console.log(f.padEnd(24), 'defined:', perFile[f]._localFns.join(','), '| called:', helpers.map(([k, v]) => k.slice(11) + '×' + v).join(' ') || '(none)')
}

console.log('\n=== non-hook global calls ===')
console.log(Object.entries(totals).filter(([k]) => k.startsWith('otherCall:')).sort((a, b) => b[1] - a[1]).map(([k, v]) => k.slice(10) + '=' + v).join(' '))
