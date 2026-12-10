const fs = require('fs');
const path = require('path');

const pasta = path.join(__dirname, '..', 'db', 'migrations');
const ARQUIVO = '010_mensagens_imagem.sql';
const sql = fs.readFileSync(path.join(pasta, ARQUIVO), 'utf8');

const semComentarios = (texto) =>
  texto
    .split('\n')
    .filter((linha) => !linha.trim().startsWith('--'))
    .join('\n');

const comandos = semComentarios(sql).replace(/\s+/g, ' ');

const nomesAnteriores = fs
  .readdirSync(pasta)
  .filter((arquivo) => arquivo.endsWith('.sql') && arquivo < ARQUIVO)
  .flatMap((arquivo) => {
    const texto = semComentarios(fs.readFileSync(path.join(pasta, arquivo), 'utf8'));
    return [
      ...texto.matchAll(/CREATE\s+(?:UNIQUE\s+)?INDEX\s+(?:IF\s+NOT\s+EXISTS\s+)?(\w+)/gi),
      ...texto.matchAll(/CONSTRAINT\s+(\w+)/gi),
    ].map((m) => m[1]);
  });

describe('migration 010_mensagens_imagem.sql', () => {
  it('é a próxima migration depois da 009', () => {
    const arquivos = fs.readdirSync(pasta).filter((arquivo) => arquivo.endsWith('.sql')).sort();
    expect(arquivos).toContain('009_mensagens_publicacao.sql');
    expect(arquivos[arquivos.indexOf('009_mensagens_publicacao.sql') + 1]).toBe(ARQUIVO);
  });

  it('recria o CHECK de tipo aceitando texto, publicacao e imagem', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.mensagens DROP CONSTRAINT IF EXISTS mensagens_tipo_check; ALTER TABLE public\.mensagens ADD CONSTRAINT mensagens_tipo_check CHECK \(\(tipo\)::text = ANY \(ARRAY\['texto'::text, 'publicacao'::text, 'imagem'::text\]\)\);/
    );
  });

  it('adiciona imagem_url, imagem_largura e imagem_altura opcionais', () => {
    expect(comandos).toMatch(/ALTER TABLE public\.mensagens ADD COLUMN IF NOT EXISTS imagem_url text;/);
    expect(comandos).toMatch(/ALTER TABLE public\.mensagens ADD COLUMN IF NOT EXISTS imagem_largura integer;/);
    expect(comandos).toMatch(/ALTER TABLE public\.mensagens ADD COLUMN IF NOT EXISTS imagem_altura integer;/);
    expect(comandos).not.toMatch(/ADD COLUMN[^;]*(NOT NULL|DEFAULT)/i);
  });

  it('exige imagem_url nas mensagens de tipo imagem, com DROP IF EXISTS antes para ser idempotente', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.mensagens DROP CONSTRAINT IF EXISTS mensagens_imagem_check; ALTER TABLE public\.mensagens ADD CONSTRAINT mensagens_imagem_check CHECK \(\(tipo\)::text <> 'imagem'::text OR imagem_url IS NOT NULL\);/
    );
  });

  it('os únicos DROPs são os das duas constraints recriadas', () => {
    const drops = [...comandos.matchAll(/\bDROP\b[^;]*;/gi)].map((m) => m[0]);
    expect(drops).toEqual([
      'DROP CONSTRAINT IF EXISTS mensagens_tipo_check;',
      'DROP CONSTRAINT IF EXISTS mensagens_imagem_check;',
    ]);
  });

  it('não usa CONCURRENTLY nem BEGIN/COMMIT próprios (o migrate.js já abre a transação)', () => {
    expect(comandos).not.toMatch(/\b(CONCURRENTLY|BEGIN|COMMIT)\b/i);
  });

  it('não apaga nem reescreve dados existentes', () => {
    expect(comandos).not.toMatch(/\b(DELETE|UPDATE|INSERT|TRUNCATE|RENAME)\b/i);
    expect(comandos).not.toMatch(/ALTER COLUMN/i);
    expect(comandos).not.toMatch(/DROP (COLUMN|TABLE|INDEX)/i);
  });

  it('a constraint nova não repete um nome das migrations 001 a 009, e a de tipo é a mesma da 009', () => {
    expect(nomesAnteriores).toContain('mensagens_tipo_check');
    expect(nomesAnteriores).not.toContain('mensagens_imagem_check');
  });
});
