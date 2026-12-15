
-- =====================================================
-- RACHAÍ - Estrutura inicial do banco de dados
-- =====================================================

-- 1. Perfis dos usuários

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY
        REFERENCES auth.users(id) ON DELETE CASCADE,

    name TEXT NOT NULL
        CHECK (length(trim(name)) > 0),

    avatar_url TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. Grupos

CREATE TABLE public.groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name TEXT NOT NULL
        CHECK (length(trim(name)) > 0),

    start_date DATE,
    end_date DATE,

    created_by UUID NOT NULL
        REFERENCES public.profiles(id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (
        end_date IS NULL
        OR start_date IS NULL
        OR end_date >= start_date
    )
);

-- 3. Integrantes dos grupos

CREATE TABLE public.group_members (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    group_id UUID NOT NULL
        REFERENCES public.groups(id) ON DELETE CASCADE,

    user_id UUID NOT NULL
        REFERENCES public.profiles(id),

    display_name TEXT NOT NULL
        CHECK (length(trim(display_name)) > 0),

    role TEXT NOT NULL DEFAULT 'member'
        CHECK (role IN ('admin', 'member')),

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    UNIQUE (group_id, user_id),
    UNIQUE (group_id, id)
);

CREATE INDEX idx_group_members_user
    ON public.group_members(user_id);

-- =====================================================
-- SEGURANÇA - ROW LEVEL SECURITY
-- =====================================================

ALTER TABLE public.profiles
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.groups
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.group_members
    ENABLE ROW LEVEL SECURITY;

-- Remover permissões implícitas

REVOKE ALL ON public.profiles
    FROM PUBLIC, anon, authenticated;

REVOKE ALL ON public.groups
    FROM PUBLIC, anon, authenticated;

REVOKE ALL ON public.group_members
    FROM PUBLIC, anon, authenticated;

-- Permitir leitura para usuários autenticados

GRANT SELECT ON public.profiles TO authenticated;
GRANT SELECT ON public.groups TO authenticated;
GRANT SELECT ON public.group_members TO authenticated;

-- Schema privado para funções de segurança

CREATE SCHEMA IF NOT EXISTS private;

REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;

-- Verificar se o usuário pertence ao grupo

CREATE OR REPLACE FUNCTION private.is_group_member(
    target_group_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.group_members AS gm
        WHERE gm.group_id = target_group_id
          AND gm.user_id = (SELECT auth.uid())
    );
$$;

REVOKE ALL ON FUNCTION private.is_group_member(UUID)
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION private.is_group_member(UUID)
    TO authenticated;

-- Política: usuário visualiza seu próprio perfil

CREATE POLICY "Users can view own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING (id = (SELECT auth.uid()));

-- Política: usuário visualiza seus grupos

CREATE POLICY "Members can view their groups"
ON public.groups
FOR SELECT
TO authenticated
USING (private.is_group_member(id));

-- Política: usuário visualiza integrantes de seus grupos

CREATE POLICY "Members can view group members"
ON public.group_members
FOR SELECT
TO authenticated
USING (private.is_group_member(group_id));
