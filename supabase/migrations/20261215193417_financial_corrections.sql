-- Nova migration: financial_corrections. Não modificar migrations já aplicadas.
ALTER TABLE public.planned_purchases ADD COLUMN revision integer NOT NULL DEFAULT 0 CHECK (revision >= 0);
ALTER TABLE public.expenses ADD COLUMN revision integer NOT NULL DEFAULT 0 CHECK (revision >= 0);
ALTER TABLE public.settlements
    ADD COLUMN reversed_at timestamptz,
    ADD COLUMN reversed_by_id integer,
    ADD CONSTRAINT settlements_reversal_pair CHECK ((reversed_at IS NULL) = (reversed_by_id IS NULL)),
    ADD CONSTRAINT settlements_reversal_member_fk FOREIGN KEY (group_id, reversed_by_id)
        REFERENCES public.group_members(group_id, id);

CREATE OR REPLACE FUNCTION public.update_planned_purchase(
    p_group_id uuid, p_purchase_id uuid, p_expected_revision integer,
    p_description text, p_category text, p_estimated_amount bigint,
    p_participant_ids integer[]
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_ids integer[];
BEGIN
    PERFORM private.lock_financial_group(p_group_id);
    v_ids := private.validate_participants(p_group_id, p_participant_ids);
    IF EXISTS (SELECT 1 FROM public.expenses WHERE group_id = p_group_id AND planned_purchase_id = p_purchase_id) THEN
        RAISE EXCEPTION 'Não é possível editar uma compra realizada.';
    END IF;
    UPDATE public.planned_purchases
       SET description = trim(p_description), category = p_category,
           estimated_amount = p_estimated_amount, revision = revision + 1
     WHERE group_id = p_group_id AND id = p_purchase_id AND revision = p_expected_revision;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Compra alterada ou excluída. Feche o formulário e abra novamente.';
    END IF;
    DELETE FROM public.planned_purchase_participants WHERE group_id = p_group_id AND purchase_id = p_purchase_id;
    INSERT INTO public.planned_purchase_participants(purchase_id, group_id, member_id)
    SELECT p_purchase_id, p_group_id, u.id FROM unnest(v_ids) AS u(id);
END;
$$;

CREATE OR REPLACE FUNCTION public.update_expense(
    p_group_id uuid, p_expense_id uuid, p_expected_revision integer,
    p_description text, p_category text, p_amount bigint,
    p_paid_by_id integer, p_participant_ids integer[]
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_ids integer[];
    v_count integer;
BEGIN
    PERFORM private.lock_financial_group(p_group_id);
    v_ids := private.validate_participants(p_group_id, p_participant_ids);
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Valor da despesa inválido.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.group_members WHERE group_id = p_group_id AND id = p_paid_by_id) THEN
        RAISE EXCEPTION 'Pagador inválido.';
    END IF;
    -- Preserva ID, data original e vínculo com a compra planejada.
    UPDATE public.expenses SET description = trim(p_description), category = p_category,
        amount = p_amount, paid_by_id = p_paid_by_id, revision = revision + 1
    WHERE group_id = p_group_id AND id = p_expense_id AND revision = p_expected_revision;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Despesa alterada ou excluída. Feche o formulário e abra novamente.';
    END IF;
    v_count := cardinality(v_ids);
    DELETE FROM public.expense_splits WHERE group_id = p_group_id AND expense_id = p_expense_id;
    INSERT INTO public.expense_splits(expense_id, group_id, member_id, amount)
    SELECT p_expense_id, p_group_id, u.id,
        p_amount / v_count + CASE WHEN u.position <= p_amount % v_count THEN 1 ELSE 0 END
    FROM unnest(v_ids) WITH ORDINALITY AS u(id, position);
END;
$$;

CREATE OR REPLACE FUNCTION public.reverse_settlement(p_group_id uuid, p_settlement_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_actor integer;
    v_role text;
    v_payment public.settlements%ROWTYPE;
BEGIN
    PERFORM private.lock_financial_group(p_group_id);
    SELECT id, role INTO v_actor, v_role FROM public.group_members
    WHERE group_id = p_group_id AND user_id = auth.uid();
    IF NOT FOUND THEN RAISE EXCEPTION 'Acesso ao grupo não autorizado.'; END IF;
    SELECT * INTO v_payment FROM public.settlements WHERE group_id = p_group_id AND id = p_settlement_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'Pagamento não encontrado.'; END IF;
    IF v_role <> 'admin' AND v_actor NOT IN (v_payment.from_member_id, v_payment.to_member_id) THEN
        RAISE EXCEPTION 'Somente o administrador, pagador ou destinatário pode estornar.';
    END IF;
    IF v_payment.reversed_at IS NOT NULL THEN RAISE EXCEPTION 'Pagamento já estornado.'; END IF;
    UPDATE public.settlements SET reversed_at = now(), reversed_by_id = v_actor
    WHERE group_id = p_group_id AND id = p_settlement_id;
END;
$$;

REVOKE ALL ON FUNCTION public.update_planned_purchase(uuid, uuid, integer, text, text, bigint, integer[]),
    public.update_expense(uuid, uuid, integer, text, text, bigint, integer, integer[]),
    public.reverse_settlement(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.update_planned_purchase(uuid, uuid, integer, text, text, bigint, integer[]),
    public.update_expense(uuid, uuid, integer, text, text, bigint, integer, integer[]),
    public.reverse_settlement(uuid, uuid) TO authenticated;

-- Acertos estornados permanecem no histórico, mas não entram no saldo.
CREATE OR REPLACE FUNCTION private.get_member_balance(p_group_id uuid, p_member_id integer)
RETURNS numeric LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT COALESCE((SELECT SUM(amount) FROM public.expenses WHERE group_id = p_group_id AND paid_by_id = p_member_id), 0)
         - COALESCE((SELECT SUM(amount) FROM public.expense_splits WHERE group_id = p_group_id AND member_id = p_member_id), 0)
         + COALESCE((SELECT SUM(amount) FROM public.settlements WHERE group_id = p_group_id AND from_member_id = p_member_id AND reversed_at IS NULL), 0)
         - COALESCE((SELECT SUM(amount) FROM public.settlements WHERE group_id = p_group_id AND to_member_id = p_member_id AND reversed_at IS NULL), 0);
$$;
REVOKE ALL ON FUNCTION private.get_member_balance(uuid, integer) FROM PUBLIC, anon, authenticated;

-- Atualizar leitura financeira sem alterar a assinatura da RPC.
CREATE OR REPLACE FUNCTION public.get_financial_snapshot(p_group_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
    SELECT jsonb_build_object(
        'trip', jsonb_build_object(
            'id', g.id,
            'name', g.name,
            'startDate', g.start_date,
            'endDate', g.end_date
        ),
        'members', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', m.id,
                'name', m.display_name
            ) ORDER BY m.id)
            FROM public.group_members m
            WHERE m.group_id = g.id
        ), '[]'::jsonb),
        'purchases', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', p.id,
                'description', p.description,
                'category', p.category,
                'estimatedAmount', p.estimated_amount,
                'createdAt', p.created_at,
                'revision', p.revision,
                'participantIds', COALESCE((
                    SELECT jsonb_agg(pp.member_id ORDER BY pp.member_id)
                    FROM public.planned_purchase_participants pp
                    WHERE pp.group_id = g.id AND pp.purchase_id = p.id
                ), '[]'::jsonb)
            ) ORDER BY p.created_at DESC, p.id DESC)
            FROM public.planned_purchases p
            WHERE p.group_id = g.id
        ), '[]'::jsonb),
        'expenses', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', e.id,
                'description', e.description,
                'category', e.category,
                'amount', e.amount,
                'paidById', e.paid_by_id,
                'createdAt', e.created_at,
                'revision', e.revision,
                'plannedPurchaseId', e.planned_purchase_id,
                'participantIds', COALESCE((
                    SELECT jsonb_agg(s.member_id ORDER BY s.member_id)
                    FROM public.expense_splits s
                    WHERE s.group_id = g.id AND s.expense_id = e.id
                ), '[]'::jsonb),
                'shares', COALESCE((
                    SELECT jsonb_object_agg(s.member_id::text, s.amount)
                    FROM public.expense_splits s
                    WHERE s.group_id = g.id AND s.expense_id = e.id
                ), '{}'::jsonb)
            ) ORDER BY e.created_at DESC, e.id DESC)
            FROM public.expenses e
            WHERE e.group_id = g.id
        ), '[]'::jsonb),
        'settlements', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', s.id,
                'fromMemberId', s.from_member_id,
                'toMemberId', s.to_member_id,
                'amount', s.amount,
                'createdAt', s.created_at,
                'reversedAt', s.reversed_at,
                'reversedById', s.reversed_by_id
            ) ORDER BY s.created_at DESC, s.id DESC)
            FROM public.settlements s
            WHERE s.group_id = g.id
        ), '[]'::jsonb)
    )
    FROM public.groups g
    WHERE g.id = p_group_id;
$$;

REVOKE ALL ON FUNCTION public.get_financial_snapshot(UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.get_financial_snapshot(UUID)
TO authenticated;

