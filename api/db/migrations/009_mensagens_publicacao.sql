-- Migration 009: tipo e publicação compartilhada nas mensagens (v1.2.3, issue #335).

ALTER TABLE public.mensagens
  ADD COLUMN IF NOT EXISTS tipo character varying(20) NOT NULL DEFAULT 'texto'
    CONSTRAINT mensagens_tipo_check CHECK ((tipo)::text = ANY (ARRAY['texto'::text, 'publicacao'::text]));

ALTER TABLE public.mensagens
  ADD COLUMN IF NOT EXISTS publicacao_id uuid
    CONSTRAINT mensagens_publicacao_id_fkey REFERENCES public.publicacoes(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS mensagens_publicacao_id_idx
  ON public.mensagens USING btree (publicacao_id)
  WHERE publicacao_id IS NOT NULL;
