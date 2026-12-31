declare module '*.mp3' {
	/** Metro's id for the file, which `Asset.fromModule` looks up. */
	const source: number
	export default source
}
