// SPDX-FileCopyrightText: Copyright (C) 2020 The HMCL Authors
// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-HMCL
// Cheems Android subset: feature-only rules, no desktop defaults or Gson adapters.
package org.jackhuang.hmcl.game;

import java.util.*;
import java.util.regex.*;
import java.util.stream.Collectors;

public record RuledArgument(List<CompatibilityRule> rules, List<String> value) implements Argument {

    @Override
    public List<String> toString(Map<String, String> keys, Map<String, Boolean> features) {
        if (CompatibilityRule.appliesToCurrentEnvironment(rules, features) && value != null)
            return value.stream()
                    .filter(Objects::nonNull)
                    .map(StringArgument::new)
                    .map(str -> str.toString(keys, features).get(0))
                    .collect(Collectors.toList());
        return Collections.emptyList();
    }
}
