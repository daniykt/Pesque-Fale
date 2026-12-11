const fs = require('fs');
const path = require('path');

const pasta = path.join(__dirname, '..', 'db', 'migrations');
const ARQUIVO = '013_dispositivos_push.sql';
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
    ].map((m) => m[1]);
  });

describe('migration 013_dispositivos_push.sql', () => {
  it('é a próxima migration depois da 012', () => {
    const arquivos = fs.readdirSync(pasta).filter((arquivo) => arquivo.endsWith('.sql')).sort();
    expect(arquivos).toContain('012_sugestoes_ponto.sql');
    expect(arquivos[arquivos.indexOf('012_sugestoes_ponto.sql') + 1]).toBe(ARQUIVO);
  });

  it('cria a tabela e o índice só se ainda não existirem', () => {
    expect(comandos).toMatch(/CREATE TABLE IF NOT EXISTS public\.dispositivos_push \(/);
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS dispositivos_push_usuario_id_idx ON public\.dispositivos_push USING btree \(usuario_id\);/
    );
    expect(comandos).not.toMatch(/CREATE (TABLE|(UNIQUE )?INDEX) (?!IF NOT EXISTS)/i);
  });

  it('tem as colunas do dispositivo, todas obrigatórias', () => {
    const colunas = [
      ...comandos.matchAll(/[(,] (\w+) (?:uuid|character|timestamp|text)/gi),
    ].map((m) => m[1]);
    expect(colunas).toEqual([
      'id',
      'usuario_id',
      'token',
      'plataforma',
      'criado_em',
      'atualizado_em',
    ]);
    expect(comandos).toMatch(/id uuid DEFAULT gen_random_uuid\(\) NOT NULL,/);
    expect(comandos).toMatch(/usuario_id uuid NOT NULL,/);
    expect(comandos).toMatch(/token text NOT NULL,/);
    expect(comandos).toMatch(/plataforma character varying\(20\) NOT NULL,/);
    expect(comandos).toMatch(/criado_em timestamp with time zone DEFAULT now\(\) NOT NULL,/);
    expect(comandos).toMatch(/atualizado_em timestamp with time zone DEFAULT now\(\) NOT NULL,/);
  });

  it('cada token pertence a um único registro', () => {
    expect(comandos).toMatch(/CONSTRAINT dispositivos_push_pkey PRIMARY KEY \(id\)/);
    expect(comandos).toMatch(/CONSTRAINT dispositivos_push_token_key UNIQUE \(token\)/);
  });

  it('aceita só android como plataforma', () => {
    expect(comandos).toMatch(
      /CONSTRAINT dispositivos_push_plataforma_check CHECK \(\(plataforma\)::text = ANY \(ARRAY\['android'::text\]\)\)/
    );
  });

  it('apaga os dispositivos junto com o usuário', () => {
    expect(comandos).toMatch(
      /CONSTRAINT dispositivos_push_usuario_id_fkey FOREIGN KEY \(usuario_id\) REFERENCES public\.usuarios\(id\) ON DELETE CASCADE/
    );
  });

  it('não usa CONCURRENTLY nem BEGIN/COMMIT próprios (o migrate.js já abre a transação)', () => {
    expect(comandos).not.toMatch(/\b(CONCURRENTLY|BEGIN|COMMIT)\b/i);
  });

  it('não mexe em dados nem em tabelas existentes', () => {
    const semFks = comandos.replace(/ON DELETE CASCADE/g, '');
    expect(semFks).not.toMatch(/\b(DELETE|UPDATE|INSERT|TRUNCATE|RENAME|DROP|ALTER)\b/i);
  });

  it('a tabela, as constraints e o índice não repetem nomes das migrations 001 a 012', () => {
    expect(nomesAnteriores).toContain('sugestoes_ponto');
    for (const nome of [
      'dispositivos_push',
      'dispositivos_push_pkey',
      'dispositivos_push_token_key',
      'dispositivos_push_plataforma_check',
      'dispositivos_push_usuario_id_fkey',
      'dispositivos_push_usuario_id_idx',
    ]) {
      expect(nomesAnteriores).not.toContain(nome);
    }
  });
});
