import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {describe, it} from 'node:test'

import {descriptionProblem} from './pr-description.mjs'

const TEMPLATE = readFileSync(
	new URL('../.github/pull_request_template.md', import.meta.url),
	'utf8',
)

/** The template with `text` typed under the line `after`. */
function fill(template, after, text) {
	assert.ok(template.includes(`${after}\n`), `the template has no line "${after}"`)
	return template.replace(`${after}\n`, `${after}\n\n${text}\n`)
}

describe('descriptionProblem', () => {
	it('rejects an empty description', () => {
		assert.match(descriptionProblem(''), /no description/u)
		assert.match(descriptionProblem(' \r\n<!-- a comment -->\r\n'), /no description/u)
	})

	it('rejects the template left as it was', () => {
		assert.match(descriptionProblem(TEMPLATE), /no description/u)
	})

	it('accepts any text that does not use the template', () => {
		assert.equal(descriptionProblem('Fixes the typo on the About screen.'), null)
		assert.equal(descriptionProblem('## Summary\n- Adds hours\n\n## Testing\n'), null)
	})

	it('rejects a template whose "How I checked" was left blank', () => {
		const body = fill(TEMPLATE, '## Why', 'The row could not be tapped.')
		assert.match(descriptionProblem(body), /"How I checked" is empty/u)
	})

	it('rejects a template whose "Not checked" was left blank', () => {
		const body = fill(TEMPLATE, '## How I checked', 'Tapped the row on a simulator.')
		assert.match(descriptionProblem(body), /"Not checked" is empty/u)
	})

	it('accepts a filled-in template, however its lines end', () => {
		const body = fill(
			fill(TEMPLATE, '## How I checked', 'Tapped the row on a simulator.'),
			'**Not checked:**',
			'- Android',
		)
		assert.equal(descriptionProblem(body), null)
		assert.equal(descriptionProblem(body.replaceAll('\n', '\r\n')), null)
	})

	it('accepts "Not checked" answered on its own line, or left out', () => {
		assert.equal(descriptionProblem('## How I checked\nRan it.\n\n**Not checked:** Nothing'), null)
		assert.equal(descriptionProblem('## How I checked\nRan it.'), null)
	})

	it('reads subsections as part of "How I checked"', () => {
		assert.equal(descriptionProblem('## How I checked\n\n### On a phone\n\nRan it.'), null)
	})
})
