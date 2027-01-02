/**
 * Decide whether a pull request's growth passes the size gates.
 */

import {formatBytes} from './format.mjs'

/**
 * How much Hermes bytecode one pull request may add before the gate fails.
 * Bytecode is what the app ships, so it is what the gate measures.
 */
export const HERMES_GROWTH_LIMIT_BYTES = 10 * 1024

/** The label that lets intended growth through. */
export const ACCEPT_LABEL = 'size/accepted'

/**
 * Passes growth up to and including the limit, any growth on a pull request
 * labeled ACCEPT_LABEL, and any pull request with no baseline to compare.
 * `kind` says which: `within`, `accepted`, `over` (failed) or `unchecked`
 * (nothing to compare), so the report can say why it passed; all but
 * `unchecked` carry the `limit` they were held to.
 */
export function decideGate({hermes, labels, limit = HERMES_GROWTH_LIMIT_BYTES}) {
	if (hermes === null) {
		return {
			kind: 'unchecked',
			pass: true,
			message: 'No baseline to compare with, so the size gate passes.',
		}
	}
	if (hermes.delta <= limit) {
		return {kind: 'within', pass: true, limit, message: `Within the ${formatBytes(limit)} limit.`}
	}
	let growth = `Hermes bytecode grew ${formatBytes(hermes.delta)}, over the ${formatBytes(limit)} limit.`
	if (labels.includes(ACCEPT_LABEL)) {
		return {
			kind: 'accepted',
			pass: true,
			limit,
			message: `${growth} Growth accepted with \`${ACCEPT_LABEL}\`.`,
		}
	}
	return {
		kind: 'over',
		pass: false,
		limit,
		message: `${growth} Add the \`${ACCEPT_LABEL}\` label if the growth is intended.`,
	}
}
