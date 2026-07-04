function [state_next, shed_frac_next, confirm_t_next, restore_t_next] = ...
    ufls_automaton(f, state, shed_frac, confirm_t, restore_t, p, dt)
% state: 0=NORMAL 1=ALERT 2=SHED_STAGE1 3=SHED_STAGE2 4=SHED_STAGE3 5=RESTORING

state_next     = state;
shed_frac_next = shed_frac;
confirm_t_next = confirm_t;
restore_t_next = restore_t;

switch state
    case 0
        if f < p.f_alert
            state_next     = 1;
            confirm_t_next = 0;
        end

    case 1
        if f >= p.f_alert
            state_next = 0;
        elseif f < p.f_stage1
            confirm_t_next = confirm_t + dt;
            if confirm_t_next >= p.t_confirm
                state_next     = 2;
                shed_frac_next = p.shed_stage1;
                confirm_t_next = 0;
                restore_t_next = 0;
            end
        else
            confirm_t_next = 0;
        end

    case 2
        if f < p.f_stage2
            confirm_t_next = confirm_t + dt;
            if confirm_t_next >= p.t_confirm
                state_next     = 3;
                shed_frac_next = p.shed_stage2;
                confirm_t_next = 0;
            end
        else
            confirm_t_next = 0;
            [state_next, restore_t_next] = check_restore(f, state, restore_t, dt, p);
        end

    case 3
        if f < p.f_stage3
            confirm_t_next = confirm_t + dt;
            if confirm_t_next >= p.t_confirm
                state_next     = 4;
                shed_frac_next = p.shed_stage3;
                confirm_t_next = 0;
            end
        else
            confirm_t_next = 0;
            [state_next, restore_t_next] = check_restore(f, state, restore_t, dt, p);
        end

    case 4
        [state_next, restore_t_next] = check_restore(f, state, restore_t, dt, p);

    case 5
        if f < p.f_restore
            restore_t_next = 0;
        else
            restore_t_next = restore_t + dt;
            if restore_t_next >= p.t_restore_hold
                if shed_frac >= p.shed_stage3 - 1e-9
                    shed_frac_next = p.shed_stage2;
                elseif shed_frac >= p.shed_stage2 - 1e-9
                    shed_frac_next = p.shed_stage1;
                else
                    shed_frac_next = 0;
                end
                restore_t_next = 0;
                if shed_frac_next <= 0
                    state_next = 0;
                end
            end
        end
end
end

function [state_next, restore_t_next] = check_restore(f, state, restore_t, dt, p)
if f >= p.f_restore
    restore_t_next = restore_t + dt;
    if restore_t_next >= p.t_restore_hold
        state_next     = 5;
        restore_t_next = 0;
    else
        state_next = state;
    end
else
    restore_t_next = 0;
    state_next     = state;
end
end
