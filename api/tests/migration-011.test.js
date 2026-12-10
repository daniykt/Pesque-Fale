const fs = require('fs');
const path = require('path');

const pasta = path.join(__dirname, '..', 'db', 'migrations');
const ARQUIVO = '011_refresh_tokens.sql';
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

describe('migration 011_refresh_tokens.sql', () => {
  it('é a próxima migration depois da 010', () => {
    const arquivos = fs.readdirSync(pasta).filter((arquivo) => arquivo.endsWith('.sql')).sort();
    expect(arquivos).toContain('010_mensagens_imagem.sql');
    expect(arquivos[arquivos.indexOf('010_mensagens_imagem.sql') + 1]).toBe(ARQUIVO);
  });

  it('cria a tabela e o índice só se ainda não existirem', () => {
    expect(comandos).toMatch(/CREATE TABLE IF NOT EXISTS public\.refresh_tokens \(/);
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS refresh_tokens_usuario_id_idx ON public\.refresh_tokens USING btree \(usuario_id\);/
    );
    expect(comandos).not.toMatch(/CREATE (TABLE|(UNIQUE )?INDEX) (?!IF NOT EXISTS)/i);
  });

  it('tem as colunas esperadas, com o hash de 64 caracteres e revogado_em opcional', () => {
    expect(comandos).toMatch(/id uuid DEFAULT gen_random_uuid\(\) NOT NULL,/);
    expect(comandos).toMatch(/usuario_id uuid NOT NULL,/);
    expect(comandos).toMatch(/token_hash character\(64\) NOT NULL,/);
    expect(comandos).toMatch(/criado_em timestamp with time zone DEFAULT now\(\) NOT NULL,/);
    expect(comandos).toMatch(/expira_em timestamp with time zone NOT NULL,/);
    expect(comandos).toMatch(/revogado_em timestamp with time zone,/);
    expect(comandos).not.toMatch(/revogado_em[^,]*NOT NULL/i);
  });

  it('não tem coluna para o token em texto puro', () => {
    const colunas = [...comandos.matchAll(/[(,] (\w+) (?:uuid|character|timestamp|text|varchar)/gi)].map((m) => m[1]);
    expect(colunas).toEqual(['id', 'usuario_id', 'token_hash', 'criado_em', 'expira_em', 'revogado_em']);
  });

  it('tem chave primária, hash único e apaga os tokens junto com o usuário', () => {
    expect(comandos).toMatch(/CONSTRAINT refresh_tokens_pkey PRIMARY KEY \(id\)/);
    expect(comandos).toMatch(/CONSTRAINT refresh_tokens_token_hash_key UNIQUE \(token_hash\)/);
    expect(comandos).toMatch(
      /CONSTRAINT refresh_tokens_usuario_id_fkey FOREIGN KEY \(usuario_id\) REFERENCES public\.usuarios\(id\) ON DELETE CASCADE/
    );
  });

  it('não usa CONCURRENTLY nem BEGIN/COMMIT próprios (o migrate.js já abre a transação)', () => {
    expect(comandos).not.toMatch(/\b(CONCURRENTLY|BEGIN|COMMIT)\b/i);
  });

  it('não mexe em tabelas nem dados existentes', () => {
    const semCascade = comandos.replace('ON DELETE CASCADE', '');
    expect(semCascade).not.toMatch(/\b(DELETE|UPDATE|INSERT|TRUNCATE|RENAME|DROP)\b/i);
    expect(comandos).not.toMatch(/ALTER TABLE/i);
  });

  it('a tabela, as constraints e o índice não repetem nomes das migrations 001 a 010', () => {
    expect(nomesAnteriores).toContain('usuarios');
    for (const nome of [
      'refresh_tokens',
      'refresh_tokens_pkey',
      'refresh_tokens_token_hash_key',
      'refresh_tokens_usuario_id_fkey',
      'refresh_tokens_usuario_id_idx',
    ]) {
      expect(nomesAnteriores).not.toContain(nome);
    }
  });
});
