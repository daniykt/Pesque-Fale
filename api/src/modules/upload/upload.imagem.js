const MIME_PERMITIDOS = ['image/jpeg', 'image/png', 'image/webp'];

function detectarMimeReal(buffer) {
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) return 'image/jpeg';
  if (buffer[0] === 0x89 && buffer[1] === 0x50 && buffer[2] === 0x4e && buffer[3] === 0x47) return 'image/png';
  if (buffer[0] === 0x52 && buffer[1] === 0x49 && buffer[2] === 0x46 && buffer[3] === 0x46) return 'image/webp';
  return null;
}

function handleMulterError(err, req, res, next) {
  if (err.code === 'LIMIT_FILE_SIZE') {
    return res.status(413).json({
      error: 'ARQUIVO_MUITO_GRANDE',
      message: 'O arquivo deve ter no máximo 5MB.',
    });
  }
  if (err.message === 'FORMATO_INVALIDO') {
    return res.status(415).json({
      error: 'FORMATO_INVALIDO',
      message: 'Formato inválido. Use jpeg, png ou webp.',
    });
  }
  next(err);
}

module.exports = { MIME_PERMITIDOS, detectarMimeReal, handleMulterError };
