-- Migration 011: refresh tokens com hash, rotação e revogação no logout (v1.3.2, issue #340).

CREATE TABLE IF NOT EXISTS public.refresh_tokens (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  usuario_id uuid NOT NULL,
  token_hash character(64) NOT NULL,
  criado_em timestamp with time zone DEFAULT now() NOT NULL,
  expira_em timestamp with time zone NOT NULL,
  revogado_em timestamp with time zone,
  CONSTRAINT refresh_tokens_pkey PRIMARY KEY (id),
  CONSTRAINT refresh_tokens_token_hash_key UNIQUE (token_hash),
  CONSTRAINT refresh_tokens_usuario_id_fkey FOREIGN KEY (usuario_id)
    REFERENCES public.usuarios(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS refresh_tokens_usuario_id_idx
  ON public.refresh_tokens USING btree (usuario_id);
