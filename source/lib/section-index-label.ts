/**
 * The letter (or short group name) a native A-Z jumplist rail shows for the
 * `Section` this is attached to. Drawn by `@expo/ui` on iOS 26+; below that it
 * no-ops.
 */
export function sectionIndexLabel(label: string): {$type: 'sectionIndexLabel'; label: string} {
	return {$type: 'sectionIndexLabel', label}
}
