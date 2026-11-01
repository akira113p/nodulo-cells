extends RefCounted
## Leitura de arquivos crus que funciona no editor e no jogo exportado (res:// dentro do .pck): os assets extraídos de outros jogos são lidos
## como arquivo, não como recurso importado, então o export precisa incluí-los (include_filter do export_presets.cfg).


## A imagem do arquivo (png, jpg ou webp) ou null. Lê os bytes e decodifica: sem o aviso do Image.load_from_file para res://.
static func imagem(caminho: String) -> Image:
	if not FileAccess.file_exists(caminho):
		return null
	var bytes := FileAccess.get_file_as_bytes(caminho)
	if bytes.is_empty():
		return null
	var img := Image.new()
	var erro := ERR_FILE_UNRECOGNIZED
	match caminho.get_extension().to_lower():
		"png":
			erro = img.load_png_from_buffer(bytes)
		"jpg", "jpeg":
			erro = img.load_jpg_from_buffer(bytes)
		"webp":
			erro = img.load_webp_from_buffer(bytes)
	return img if erro == OK and not img.is_empty() else null


## Existe como recurso importado (vale no jogo exportado) ou como arquivo cru (vale no editor)?
static func existe(caminho: String) -> bool:
	return ResourceLoader.exists(caminho) or FileAccess.file_exists(caminho)


## A textura de um png/jpg/webp: o recurso importado (único jeito no jogo exportado, onde o arquivo cru não vai no .pck) ou, sem import,
## o arquivo cru. null se não houver.
static func textura(caminho: String) -> Texture2D:
	if ResourceLoader.exists(caminho):
		var r = load(caminho)
		if r is Texture2D:
			return r
	var img := imagem(caminho)
	return ImageTexture.create_from_image(img) if img != null else null


## O áudio de um ogg/wav/mp3: o recurso importado ou o arquivo cru. null se não houver.
static func audio(caminho: String) -> AudioStream:
	if ResourceLoader.exists(caminho):
		var r = load(caminho)
		if r is AudioStream:
			return r
	if not FileAccess.file_exists(caminho):
		return null
	match caminho.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(caminho)
		"wav":
			return AudioStreamWAV.load_from_file(caminho)
		"mp3":
			return AudioStreamMP3.load_from_file(caminho)
	return null
