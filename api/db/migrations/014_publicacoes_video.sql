-- Migration 014: vídeos nas publicações e registro dos uploads assinados (v1.3.5, issue #339).

ALTER TABLE public.publicacoes
  ADD COLUMN IF NOT EXISTS video_url text,
  ADD COLUMN IF NOT EXISTS video_public_id text,
  ADD COLUMN IF NOT EXISTS video_duracao numeric(4,1),
  ADD COLUMN IF NOT EXISTS video_largura integer,
  ADD COLUMN IF NOT EXISTS video_altura integer;

ALTER TABLE public.publicacoes DROP CONSTRAINT IF EXISTS publicacoes_video_check;
ALTER TABLE public.publicacoes ADD CONSTRAINT publicacoes_video_check CHECK (
  (video_url IS NULL AND video_public_id IS NULL AND video_duracao IS NULL
    AND video_largura IS NULL AND video_altura IS NULL)
  OR (video_url IS NOT NULL AND video_public_id IS NOT NULL AND imagem_url IS NOT NULL
    AND video_duracao > 0 AND video_duracao <= 30.5
    AND video_largura > 0 AND video_altura > 0)
);

CREATE UNIQUE INDEX IF NOT EXISTS publicacoes_video_public_id_key
  ON public.publicacoes USING btree (video_public_id) WHERE video_public_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS publicacoes_videos_criado_em_idx
  ON public.publicacoes USING btree (criado_em DESC) WHERE video_url IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.uploads_video (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  usuario_id uuid NOT NULL,
  public_id text NOT NULL,
  criado_em timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT uploads_video_pkey PRIMARY KEY (id),
  CONSTRAINT uploads_video_public_id_key UNIQUE (public_id),
  CONSTRAINT uploads_video_usuario_id_fkey FOREIGN KEY (usuario_id)
    REFERENCES public.usuarios(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS uploads_video_usuario_id_criado_em_idx
  ON public.uploads_video USING btree (usuario_id, criado_em DESC);
