-- Migration 012: papel de admin nos usuários e sugestões de pontos de pesca (v1.3.3, issue #337).

ALTER TABLE public.usuarios
  ADD COLUMN IF NOT EXISTS role character varying(20) DEFAULT 'usuario' NOT NULL;

ALTER TABLE public.usuarios DROP CONSTRAINT IF EXISTS usuarios_role_check;

ALTER TABLE public.usuarios
  ADD CONSTRAINT usuarios_role_check
    CHECK ((role)::text = ANY (ARRAY['usuario'::text, 'admin'::text]));

CREATE TABLE IF NOT EXISTS public.sugestoes_ponto (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  sugerido_por uuid NOT NULL,
  nome character varying(150) NOT NULL,
  descricao text,
  latitude numeric(10,8) NOT NULL,
  longitude numeric(11,8) NOT NULL,
  cidade character varying(100) NOT NULL,
  estado character varying(2) NOT NULL,
  tipo character varying(50) NOT NULL,
  foto_url text,
  status character varying(20) DEFAULT 'pendente' NOT NULL,
  motivo_rejeicao text,
  moderado_por uuid,
  moderado_em timestamp with time zone,
  ponto_id uuid,
  criado_em timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT sugestoes_ponto_pkey PRIMARY KEY (id),
  CONSTRAINT sugestoes_ponto_tipo_check
    CHECK ((tipo)::text = ANY (ARRAY['pesqueiro'::text, 'rio'::text, 'lago'::text, 'represa'::text, 'mar'::text])),
  CONSTRAINT sugestoes_ponto_status_check
    CHECK ((status)::text = ANY (ARRAY['pendente'::text, 'aprovada'::text, 'rejeitada'::text])),
  CONSTRAINT sugestoes_ponto_sugerido_por_fkey FOREIGN KEY (sugerido_por)
    REFERENCES public.usuarios(id) ON DELETE CASCADE,
  CONSTRAINT sugestoes_ponto_moderado_por_fkey FOREIGN KEY (moderado_por)
    REFERENCES public.usuarios(id) ON DELETE SET NULL,
  CONSTRAINT sugestoes_ponto_ponto_id_fkey FOREIGN KEY (ponto_id)
    REFERENCES public.pontos_de_pesca(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS sugestoes_ponto_status_criado_em_idx
  ON public.sugestoes_ponto USING btree (status, criado_em);

CREATE INDEX IF NOT EXISTS sugestoes_ponto_sugerido_por_criado_em_idx
  ON public.sugestoes_ponto USING btree (sugerido_por, criado_em);
