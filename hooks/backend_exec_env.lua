function PLUGIN:BackendExecEnv(ctx)
    -- dotfiles の配置だけを担当する backend なので、PATH などの環境変数は提供しない。
    return {
        env_vars = {},
    }
end

