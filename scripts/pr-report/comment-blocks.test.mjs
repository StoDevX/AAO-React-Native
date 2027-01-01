import assert from 'node:assert/strict'
import {describe, it} from 'node:test'

import {carryBlocks, extractBlock, spliceBlock, wrapBlock} from './comment-blocks.mjs'

let tests = (text) => wrapBlock('uitest-report', [text])
let size = (text) => wrapBlock('app-size-estimate', [text])

describe('spliceBlock', () => {
	it('replaces the comment’s block, leaving the rest alone', () => {
		let comment = `top\n\n${tests('old')}\n\nbottom\n`
		assert.equal(spliceBlock(comment, tests('new')), `top\n\n${tests('new')}\n\nbottom\n`)
	})

	it('leaves the other job’s block alone', () => {
		let comment = `top\n\n${tests('a')}\n\n${size('old')}\n`
		assert.equal(spliceBlock(comment, size('new')), `top\n\n${tests('a')}\n\n${size('new')}\n`)
	})

	it('adds the block at the end of a comment without one', () => {
		assert.equal(spliceBlock('top\n\n', tests('new')), `top\n\n${tests('new')}\n`)
	})

	it('keeps a replacement’s $ patterns literal', () => {
		assert.equal(spliceBlock(`a\n${size('b')}\n`, size('$& $1')), `a\n${size('$& $1')}\n`)
	})

	it('refuses text that is not one of the blocks', () => {
		assert.throws(() => spliceBlock('top\n', 'stray'), /not a report block/u)
	})
})

describe('extractBlock', () => {
	it('finds the named block, or null', () => {
		let comment = `top\n${tests('a')}\n${size('b')}\nbottom`
		assert.equal(extractBlock(comment, 'app-size-estimate'), size('b'))
		assert.equal(extractBlock('top', 'app-size-estimate'), null)
	})
})

describe('carryBlocks', () => {
	it('keeps every block of the old comment in the fresh one', () => {
		let old = `old\n\n${size('b')}\n\n${tests('a')}\n`
		assert.equal(carryBlocks(old, 'fresh\n'), `fresh\n\n${tests('a')}\n\n${size('b')}\n`)
	})

	it('leaves the fresh comment alone when the old one has none', () => {
		assert.equal(carryBlocks('old\n', 'fresh\n'), 'fresh\n')
	})
})
