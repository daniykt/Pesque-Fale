const fs = require('fs');
const path = require('path');

const pasta = path.join(__dirname, '..', 'db', 'migrations');
const ARQUIVO = '009_mensagens_publicacao.sql';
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

describe('migration 009_mensagens_publicacao.sql', () => {
  it('é a próxima migration depois da 008', () => {
    const arquivos = fs.readdirSync(pasta).filter((arquivo) => arquivo.endsWith('.sql')).sort();
    expect(arquivos).toContain('008_indices_performance.sql');
    expect(arquivos[arquivos.indexOf('008_indices_performance.sql') + 1]).toBe(ARQUIVO);
  });

  it('adiciona tipo com padrão texto, não nulo e restrito a texto ou publicacao', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.mensagens ADD COLUMN IF NOT EXISTS tipo character varying\(20\) NOT NULL DEFAULT 'texto' CONSTRAINT mensagens_tipo_check CHECK \(\(tipo\)::text = ANY \(ARRAY\['texto'::text, 'publicacao'::text\]\)\);/
    );
  });

  it('adiciona publicacao_id opcional que vira NULL quando a publicação é excluída', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.mensagens ADD COLUMN IF NOT EXISTS publicacao_id uuid CONSTRAINT mensagens_publicacao_id_fkey REFERENCES public\.publicacoes\(id\) ON DELETE SET NULL;/
    );
    expect(comandos).not.toMatch(/publicacao_id uuid NOT NULL/i);
    expect(comandos).not.toMatch(/ON DELETE CASCADE/i);
  });

  it('cria o índice parcial de publicacao_id com IF NOT EXISTS', () => {
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS mensagens_publicacao_id_idx ON public\.mensagens USING btree \(publicacao_id\) WHERE publicacao_id IS NOT NULL;/
    );
  });

  it('não usa CONCURRENTLY nem BEGIN/COMMIT próprios (o migrate.js já abre a transação)', () => {
    expect(comandos).not.toMatch(/\b(CONCURRENTLY|BEGIN|COMMIT)\b/i);
  });

  it('não apaga nem reescreve dados existentes', () => {
    const semClausulaFk = comandos.replace(/ON DELETE SET NULL/g, '');
    expect(semClausulaFk).not.toMatch(/\b(DROP|DELETE|UPDATE|INSERT|TRUNCATE|RENAME)\b/i);
    expect(comandos).not.toMatch(/ALTER COLUMN/i);
  });

  it('nenhum nome de constraint ou índice novo repete um nome das migrations 001 a 008', () => {
    expect(nomesAnteriores).toContain('mensagens_status_check');
    ['mensagens_tipo_check', 'mensagens_publicacao_id_fkey', 'mensagens_publicacao_id_idx'].forEach(
      (nome) => expect(nomesAnteriores).not.toContain(nome)
    );
  });
});
