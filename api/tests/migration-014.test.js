const fs = require('fs');
const path = require('path');

const pasta = path.join(__dirname, '..', 'db', 'migrations');
const ARQUIVO = '014_publicacoes_video.sql';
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
      ...texto.matchAll(/CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?(?:public\.)?(\w+)/gi),
      ...texto.matchAll(/ADD\s+COLUMN\s+(?:IF\s+NOT\s+EXISTS\s+)?(\w+)/gi),
    ].map((m) => m[1]);
  });

describe('migration 014_publicacoes_video.sql', () => {
  it('é a próxima migration depois da 013', () => {
    const arquivos = fs.readdirSync(pasta).filter((arquivo) => arquivo.endsWith('.sql')).sort();
    expect(arquivos).toContain('013_dispositivos_push.sql');
    expect(arquivos[arquivos.indexOf('013_dispositivos_push.sql') + 1]).toBe(ARQUIVO);
  });

  it('acrescenta as colunas de vídeo opcionais em publicacoes só se ainda não existirem', () => {
    const colunas = [...comandos.matchAll(/ADD COLUMN IF NOT EXISTS (\w+) ([\w(),]+)/g)].map(
      (m) => `${m[1]} ${m[2].replace(/,$/, '')}`
    );
    expect(colunas).toEqual([
      'video_url text',
      'video_public_id text',
      'video_duracao numeric(4,1)',
      'video_largura integer',
      'video_altura integer',
    ]);
    expect(comandos).not.toMatch(/ADD COLUMN (?!IF NOT EXISTS)/i);
    expect(comandos).not.toMatch(/ADD COLUMN IF NOT EXISTS \w+ [\w(),]+ (NOT NULL|DEFAULT)/i);
  });

  it('recria a constraint do vídeo sem falhar se ela já existir', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.publicacoes DROP CONSTRAINT IF EXISTS publicacoes_video_check; ALTER TABLE public\.publicacoes ADD CONSTRAINT publicacoes_video_check CHECK \(/
    );
  });

  it('publicação sem vídeo tem todas as colunas de vídeo vazias', () => {
    expect(comandos).toMatch(
      /\(video_url IS NULL AND video_public_id IS NULL AND video_duracao IS NULL AND video_largura IS NULL AND video_altura IS NULL\)/
    );
  });

  it('publicação com vídeo exige capa, public_id, dimensões e no máximo 30,5 segundos', () => {
    expect(comandos).toMatch(
      /OR \(video_url IS NOT NULL AND video_public_id IS NOT NULL AND imagem_url IS NOT NULL AND video_duracao > 0 AND video_duracao <= 30\.5 AND video_largura > 0 AND video_altura > 0\)/
    );
  });

  it('o mesmo vídeo não vira duas publicações', () => {
    expect(comandos).toMatch(
      /CREATE UNIQUE INDEX IF NOT EXISTS publicacoes_video_public_id_key ON public\.publicacoes USING btree \(video_public_id\) WHERE video_public_id IS NOT NULL;/
    );
  });

  it('tem índice parcial para a lista de vídeos', () => {
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS publicacoes_videos_criado_em_idx ON public\.publicacoes USING btree \(criado_em DESC\) WHERE video_url IS NOT NULL;/
    );
  });

  it('cria a tabela dos uploads assinados com colunas obrigatórias', () => {
    expect(comandos).toMatch(/CREATE TABLE IF NOT EXISTS public\.uploads_video \(/);
    expect(comandos).toMatch(/id uuid DEFAULT gen_random_uuid\(\) NOT NULL,/);
    expect(comandos).toMatch(/usuario_id uuid NOT NULL,/);
    expect(comandos).toMatch(/public_id text NOT NULL,/);
    expect(comandos).toMatch(/criado_em timestamp with time zone DEFAULT now\(\) NOT NULL,/);
    expect(comandos).toMatch(/CONSTRAINT uploads_video_pkey PRIMARY KEY \(id\)/);
    expect(comandos).toMatch(/CONSTRAINT uploads_video_public_id_key UNIQUE \(public_id\)/);
  });

  it('apaga os registros de upload junto com o usuário', () => {
    expect(comandos).toMatch(
      /CONSTRAINT uploads_video_usuario_id_fkey FOREIGN KEY \(usuario_id\) REFERENCES public\.usuarios\(id\) ON DELETE CASCADE/
    );
  });

  it('tem índice para contar os uploads da pessoa nas últimas 24 horas', () => {
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS uploads_video_usuario_id_criado_em_idx ON public\.uploads_video USING btree \(usuario_id, criado_em DESC\);/
    );
  });

  it('cria tabela e índices só se ainda não existirem', () => {
    expect(comandos).not.toMatch(/CREATE (TABLE|(UNIQUE )?INDEX) (?!IF NOT EXISTS)/i);
  });

  it('não usa CONCURRENTLY nem BEGIN/COMMIT próprios (o migrate.js já abre a transação)', () => {
    expect(comandos).not.toMatch(/\b(CONCURRENTLY|BEGIN|COMMIT)\b/i);
  });

  it('não mexe em dados e só altera publicacoes acrescentando colunas e a constraint', () => {
    const semFks = comandos.replace(/ON DELETE CASCADE/g, '');
    expect(semFks).not.toMatch(/\b(DELETE|UPDATE|INSERT|TRUNCATE|RENAME)\b/i);
    expect(semFks).not.toMatch(/DROP (TABLE|COLUMN|INDEX)/i);
    expect(semFks.match(/DROP/g)).toHaveLength(1);
    const alteracoes = [...semFks.matchAll(/ALTER TABLE (\S+) (\w+ \w+)/g)].map((m) => `${m[1]} ${m[2]}`);
    expect(alteracoes).toEqual([
      'public.publicacoes ADD COLUMN',
      'public.publicacoes DROP CONSTRAINT',
      'public.publicacoes ADD CONSTRAINT',
    ]);
  });

  it('colunas, tabela, constraints e índices não repetem nomes das migrations 001 a 013', () => {
    expect(nomesAnteriores).toContain('dispositivos_push');
    for (const nome of [
      'video_url',
      'video_public_id',
      'video_duracao',
      'video_largura',
      'video_altura',
      'publicacoes_video_check',
      'publicacoes_video_public_id_key',
      'publicacoes_videos_criado_em_idx',
      'uploads_video',
      'uploads_video_pkey',
      'uploads_video_public_id_key',
      'uploads_video_usuario_id_fkey',
      'uploads_video_usuario_id_criado_em_idx',
    ]) {
      expect(nomesAnteriores).not.toContain(nome);
    }
  });
});
