
-- =====================================================
-- RACHAÍ - Estrutura financeira
-- =====================================================

-- 1. Compras planejadas

CREATE TABLE public.planned_purchases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    group_id UUID NOT NULL
        REFERENCES public.groups(id) ON DELETE CASCADE,

    description TEXT NOT NULL
        CHECK (length(trim(description)) > 0),

    category TEXT NOT NULL
        CHECK (category IN (
            'Bebidas',
            'Narguilé',
            'Mercado',
            'Transporte',
            'Hospedagem',
            'Outros'
        )),

    estimated_amount BIGINT NOT NULL
        CHECK (estimated_amount BETWEEN 1 AND 99999999999),

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    UNIQUE (group_id, id)
);


-- 2. Participantes das compras planejadas

CREATE TABLE public.planned_purchase_participants (
    purchase_id UUID NOT NULL,

    group_id UUID NOT NULL,

    member_id INTEGER NOT NULL,

    PRIMARY KEY (purchase_id, member_id),

    FOREIGN KEY (group_id, purchase_id)
        REFERENCES public.planned_purchases(group_id, id)
        ON DELETE CASCADE,

    FOREIGN KEY (group_id, member_id)
        REFERENCES public.group_members(group_id, id)
);


-- 3. Despesas realizadas

CREATE TABLE public.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    group_id UUID NOT NULL
        REFERENCES public.groups(id) ON DELETE CASCADE,

    description TEXT NOT NULL
        CHECK (length(trim(description)) > 0),

    category TEXT NOT NULL
        CHECK (category IN (
            'Bebidas',
            'Narguilé',
            'Mercado',
            'Transporte',
            'Hospedagem',
            'Outros'
        )),

    amount BIGINT NOT NULL
        CHECK (amount BETWEEN 1 AND 99999999999),

    paid_by_id INTEGER NOT NULL,

    planned_purchase_id UUID,

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    UNIQUE (group_id, id),

    UNIQUE (planned_purchase_id),

    FOREIGN KEY (group_id, paid_by_id)
        REFERENCES public.group_members(group_id, id),

    FOREIGN KEY (group_id, planned_purchase_id)
        REFERENCES public.planned_purchases(group_id, id)
        ON DELETE RESTRICT
);


-- 4. Rateios das despesas

CREATE TABLE public.expense_splits (
    expense_id UUID NOT NULL,

    group_id UUID NOT NULL,

    member_id INTEGER NOT NULL,

    amount BIGINT NOT NULL
        CHECK (amount BETWEEN 0 AND 99999999999),

    PRIMARY KEY (expense_id, member_id),

    FOREIGN KEY (group_id, expense_id)
        REFERENCES public.expenses(group_id, id)
        ON DELETE CASCADE,

    FOREIGN KEY (group_id, member_id)
        REFERENCES public.group_members(group_id, id)
);


-- 5. Acertos financeiros

CREATE TABLE public.settlements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    group_id UUID NOT NULL
        REFERENCES public.groups(id) ON DELETE CASCADE,

    from_member_id INTEGER NOT NULL,

    to_member_id INTEGER NOT NULL,

    amount BIGINT NOT NULL
        CHECK (amount BETWEEN 1 AND 99999999999),

    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CHECK (from_member_id <> to_member_id),

    FOREIGN KEY (group_id, from_member_id)
        REFERENCES public.group_members(group_id, id),

    FOREIGN KEY (group_id, to_member_id)
        REFERENCES public.group_members(group_id, id)
);


-- =====================================================
-- ÍNDICES
-- =====================================================

CREATE INDEX idx_planned_purchases_group
    ON public.planned_purchases(group_id);

CREATE INDEX idx_purchase_participants_group
    ON public.planned_purchase_participants(group_id);

CREATE INDEX idx_expenses_group
    ON public.expenses(group_id);

CREATE INDEX idx_expenses_paid_by
    ON public.expenses(paid_by_id);

CREATE INDEX idx_expense_splits_group
    ON public.expense_splits(group_id);

CREATE INDEX idx_expense_splits_member
    ON public.expense_splits(member_id);

CREATE INDEX idx_settlements_group
    ON public.settlements(group_id);


-- =====================================================
-- ROW LEVEL SECURITY
-- =====================================================

ALTER TABLE public.planned_purchases
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.planned_purchase_participants
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.expenses
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.expense_splits
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.settlements
    ENABLE ROW LEVEL SECURITY;


-- Remover permissões implícitas

REVOKE ALL ON
    public.planned_purchases,
    public.planned_purchase_participants,
    public.expenses,
    public.expense_splits,
    public.settlements
FROM PUBLIC, anon, authenticated;


-- Permitir consulta para usuários autenticados

GRANT SELECT ON
    public.planned_purchases,
    public.planned_purchase_participants,
    public.expenses,
    public.expense_splits,
    public.settlements
TO authenticated;


-- =====================================================
-- POLÍTICAS DE ACESSO
-- =====================================================

CREATE POLICY "Members can view planned purchases"
ON public.planned_purchases
FOR SELECT
TO authenticated
USING (private.is_group_member(group_id));


CREATE POLICY "Members can view purchase participants"
ON public.planned_purchase_participants
FOR SELECT
TO authenticated
USING (private.is_group_member(group_id));


CREATE POLICY "Members can view expenses"
ON public.expenses
FOR SELECT
TO authenticated
USING (private.is_group_member(group_id));


CREATE POLICY "Members can view expense splits"
ON public.expense_splits
FOR SELECT
TO authenticated
USING (private.is_group_member(group_id));


CREATE POLICY "Members can view settlements"
ON public.settlements
FOR SELECT
TO authenticated
USING (private.is_group_member(group_id));
