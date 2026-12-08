-- Migration 010: foto nas mensagens do chat, com URL e dimensões (v1.2.4, issue #336).

ALTER TABLE public.mensagens DROP CONSTRAINT IF EXISTS mensagens_tipo_check;

ALTER TABLE public.mensagens
  ADD CONSTRAINT mensagens_tipo_check
    CHECK ((tipo)::text = ANY (ARRAY['texto'::text, 'publicacao'::text, 'imagem'::text]));

ALTER TABLE public.mensagens ADD COLUMN IF NOT EXISTS imagem_url text;

ALTER TABLE public.mensagens ADD COLUMN IF NOT EXISTS imagem_largura integer;

ALTER TABLE public.mensagens ADD COLUMN IF NOT EXISTS imagem_altura integer;

ALTER TABLE public.mensagens DROP CONSTRAINT IF EXISTS mensagens_imagem_check;

ALTER TABLE public.mensagens
  ADD CONSTRAINT mensagens_imagem_check
    CHECK ((tipo)::text <> 'imagem'::text OR imagem_url IS NOT NULL);
