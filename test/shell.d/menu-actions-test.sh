#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

run_node_test <<'JS'
const fs = require('fs')
const menu = requireFromRoot('shell/plugins/menu/MenuModel.js')

const items = menu.parseMenuJsonc(
  fs.readFileSync(path.join(root, 'default/magikos/magikos-menu.jsonc'), 'utf8')
)

// Commands Magikos neither ships in bin/ nor installs from a manifest are the
// host's own tools, run straight from a menu row. Naming them here is a
// deliberate choice, so a typo'd or renamed command cannot slip in unnoticed.
const hostCommands = ['passwd', 'swaymsg']

const binDir = path.join(root, 'bin')
const manifestPackages = new Set(
  fs
    .readdirSync(path.join(root, 'install'))
    .filter(name => name.endsWith('.packages'))
    .flatMap(name =>
      fs
        .readFileSync(path.join(root, 'install', name), 'utf8')
        .split('\n')
        .map(line => line.trim())
        .filter(line => line && !line.startsWith('#'))
    )
)

function isExecutable(name) {
  try {
    fs.accessSync(path.join(binDir, name), fs.constants.X_OK)
    return true
  } catch {
    return false
  }
}

// The command words an action would actually run: assignments, guard prefixes,
// shell keywords and the presentation wrapper are peeled off so the audit sees
// `magikos-theme-set` rather than `theme=$(magikos-theme-switcher)`, and the
// inner command of a floating-terminal row rather than the wrapper itself.
function commandWords(action) {
  const words = []

  for (const rawPart of action.replace(/\\"/g, '"').split(/&&|\|\||;|\|/)) {
    let part = rawPart.trim()

    while (/^[A-Za-z_][A-Za-z0-9_]*=/.test(part)) {
      let depth = 0
      let index = part.length
      for (let i = 0; i < part.length; i++) {
        if (part[i] === '(') depth++
        else if (part[i] === ')') depth--
        else if (part[i] === ' ' && depth === 0) {
          index = i
          break
        }
      }
      part = part.slice(index).trim()
    }

    part = part.replace(/^(then|else|do|elif)\s+/, '')
    if (!part || /^(\[|if |echo |printf |fi\b)/.test(part)) continue

    if (part.startsWith('magikos-launch-floating-terminal-with-presentation')) {
      words.push(...commandWords(part.split(/\s+/).slice(1).join(' ')))
      continue
    }

    const match = part.match(/^['"]?([A-Za-z0-9_.+-]+)/)
    if (match) words.push(match[1])
  }

  return words
}

const usedBy = new Map()
for (const item of items) {
  if (!item.action) continue
  for (const word of commandWords(item.action)) {
    if (!usedBy.has(word)) usedBy.set(word, [])
    usedBy.get(word).push(item.id)
  }
}

const describe = names => names.map(name => `${name} (${usedBy.get(name).sort().join(', ')})`).join('\n')

const magikosCommands = [...usedBy.keys()].filter(name => name.startsWith('magikos-')).sort()
const brokenMagikos = magikosCommands.filter(name => !isExecutable(name))
assert(
  brokenMagikos.length === 0,
  `every Magikos command a menu action runs exists and is executable in bin/ (${magikosCommands.length} checked)`,
  describe(brokenMagikos)
)

const foreignCommands = [...usedBy.keys()].filter(name => !name.startsWith('magikos-')).sort()
const unexplained = foreignCommands.filter(
  name => !hostCommands.includes(name) && !isExecutable(name) && !manifestPackages.has(name)
)
assert(
  unexplained.length === 0,
  'every non-Magikos command a menu action runs ships in bin/, in a package manifest, or is listed as a host command',
  describe(unexplained)
)
JS
