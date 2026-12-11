const fs = require('fs');
const path = require('path');

const pasta = path.join(__dirname, '..', 'db', 'migrations');
const ARQUIVO = '012_sugestoes_ponto.sql';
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

describe('migration 012_sugestoes_ponto.sql', () => {
  it('é a próxima migration depois da 011', () => {
    const arquivos = fs.readdirSync(pasta).filter((arquivo) => arquivo.endsWith('.sql')).sort();
    expect(arquivos).toContain('011_refresh_tokens.sql');
    expect(arquivos[arquivos.indexOf('011_refresh_tokens.sql') + 1]).toBe(ARQUIVO);
  });

  it('adiciona role em usuarios com usuario como padrão', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.usuarios ADD COLUMN IF NOT EXISTS role character varying\(20\) DEFAULT 'usuario' NOT NULL;/
    );
  });

  it('recria o CHECK de role aceitando só usuario e admin, com DROP IF EXISTS antes', () => {
    expect(comandos).toMatch(
      /ALTER TABLE public\.usuarios DROP CONSTRAINT IF EXISTS usuarios_role_check; ALTER TABLE public\.usuarios ADD CONSTRAINT usuarios_role_check CHECK \(\(role\)::text = ANY \(ARRAY\['usuario'::text, 'admin'::text\]\)\);/
    );
  });

  it('cria a tabela e os índices só se ainda não existirem', () => {
    expect(comandos).toMatch(/CREATE TABLE IF NOT EXISTS public\.sugestoes_ponto \(/);
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS sugestoes_ponto_status_criado_em_idx ON public\.sugestoes_ponto USING btree \(status, criado_em\);/
    );
    expect(comandos).toMatch(
      /CREATE INDEX IF NOT EXISTS sugestoes_ponto_sugerido_por_criado_em_idx ON public\.sugestoes_ponto USING btree \(sugerido_por, criado_em\);/
    );
    expect(comandos).not.toMatch(/CREATE (TABLE|(UNIQUE )?INDEX) (?!IF NOT EXISTS)/i);
  });

  it('tem as colunas do ponto, a foto opcional e os campos da moderação', () => {
    const colunas = [
      ...comandos.matchAll(/[(,] (\w+) (?:uuid|character|numeric|timestamp|text)/gi),
    ].map((m) => m[1]);
    expect(colunas).toEqual([
      'id',
      'sugerido_por',
      'nome',
      'descricao',
      'latitude',
      'longitude',
      'cidade',
      'estado',
      'tipo',
      'foto_url',
      'status',
      'motivo_rejeicao',
      'moderado_por',
      'moderado_em',
      'ponto_id',
      'criado_em',
    ]);
    expect(comandos).toMatch(/nome character varying\(150\) NOT NULL,/);
    expect(comandos).toMatch(/latitude numeric\(10,8\) NOT NULL,/);
    expect(comandos).toMatch(/longitude numeric\(11,8\) NOT NULL,/);
    expect(comandos).toMatch(/foto_url text,/);
    expect(comandos).toMatch(/status character varying\(20\) DEFAULT 'pendente' NOT NULL,/);
    for (const opcional of ['descricao', 'foto_url', 'motivo_rejeicao', 'moderado_por', 'moderado_em', 'ponto_id']) {
      expect(comandos).not.toMatch(new RegExp(`[(,] ${opcional} [^,]*NOT NULL`));
    }
  });

  it('aceita os mesmos tipos do ponto e os três status', () => {
    expect(comandos).toMatch(
      /CONSTRAINT sugestoes_ponto_tipo_check CHECK \(\(tipo\)::text = ANY \(ARRAY\['pesqueiro'::text, 'rio'::text, 'lago'::text, 'represa'::text, 'mar'::text\]\)\)/
    );
    expect(comandos).toMatch(
      /CONSTRAINT sugestoes_ponto_status_check CHECK \(\(status\)::text = ANY \(ARRAY\['pendente'::text, 'aprovada'::text, 'rejeitada'::text\]\)\)/
    );
  });

  it('apaga a sugestão com quem sugeriu e mantém a sugestão se o moderador ou o ponto sumirem', () => {
    expect(comandos).toMatch(/CONSTRAINT sugestoes_ponto_pkey PRIMARY KEY \(id\)/);
    expect(comandos).toMatch(
      /CONSTRAINT sugestoes_ponto_sugerido_por_fkey FOREIGN KEY \(sugerido_por\) REFERENCES public\.usuarios\(id\) ON DELETE CASCADE/
    );
    expect(comandos).toMatch(
      /CONSTRAINT sugestoes_ponto_moderado_por_fkey FOREIGN KEY \(moderado_por\) REFERENCES public\.usuarios\(id\) ON DELETE SET NULL/
    );
    expect(comandos).toMatch(
      /CONSTRAINT sugestoes_ponto_ponto_id_fkey FOREIGN KEY \(ponto_id\) REFERENCES public\.pontos_de_pesca\(id\) ON DELETE SET NULL/
    );
  });

  it('não usa CONCURRENTLY nem BEGIN/COMMIT próprios (o migrate.js já abre a transação)', () => {
    expect(comandos).not.toMatch(/\b(CONCURRENTLY|BEGIN|COMMIT)\b/i);
  });

  it('não mexe em dados existentes e só derruba a constraint que recria', () => {
    const semFks = comandos.replace(/ON DELETE (CASCADE|SET NULL)/g, '');
    expect(semFks).not.toMatch(/\b(DELETE|UPDATE|INSERT|TRUNCATE|RENAME)\b/i);
    const drops = [...comandos.matchAll(/\bDROP\b[^;]*;/gi)].map((m) => m[0]);
    expect(drops).toEqual(['DROP CONSTRAINT IF EXISTS usuarios_role_check;']);
    const alteradas = [...comandos.matchAll(/ALTER TABLE public\.(\w+)/g)].map((m) => m[1]);
    expect(new Set(alteradas)).toEqual(new Set(['usuarios']));
  });

  it('a tabela, as constraints e os índices não repetem nomes das migrations 001 a 011', () => {
    expect(nomesAnteriores).toContain('refresh_tokens');
    for (const nome of [
      'sugestoes_ponto',
      'usuarios_role_check',
      'sugestoes_ponto_pkey',
      'sugestoes_ponto_tipo_check',
      'sugestoes_ponto_status_check',
      'sugestoes_ponto_sugerido_por_fkey',
      'sugestoes_ponto_moderado_por_fkey',
      'sugestoes_ponto_ponto_id_fkey',
      'sugestoes_ponto_status_criado_em_idx',
      'sugestoes_ponto_sugerido_por_criado_em_idx',
    ]) {
      expect(nomesAnteriores).not.toContain(nome);
    }
  });
});
