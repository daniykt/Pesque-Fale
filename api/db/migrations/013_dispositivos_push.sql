-- Migration 013: dispositivos que recebem notificações push (v1.3.4, issue #338).

CREATE TABLE IF NOT EXISTS public.dispositivos_push (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  usuario_id uuid NOT NULL,
  token text NOT NULL,
  plataforma character varying(20) NOT NULL,
  criado_em timestamp with time zone DEFAULT now() NOT NULL,
  atualizado_em timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT dispositivos_push_pkey PRIMARY KEY (id),
  CONSTRAINT dispositivos_push_token_key UNIQUE (token),
  CONSTRAINT dispositivos_push_plataforma_check
    CHECK ((plataforma)::text = ANY (ARRAY['android'::text])),
  CONSTRAINT dispositivos_push_usuario_id_fkey FOREIGN KEY (usuario_id)
    REFERENCES public.usuarios(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS dispositivos_push_usuario_id_idx
  ON public.dispositivos_push USING btree (usuario_id);
