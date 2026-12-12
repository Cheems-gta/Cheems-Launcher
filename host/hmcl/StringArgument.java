// SPDX-FileCopyrightText: Copyright (C) 2020 The HMCL Authors
// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-HMCL
// Cheems Android subset: feature-only rules, no desktop defaults or Gson adapters.
package org.jackhuang.hmcl.game;

import java.util.*;
import java.util.regex.*;
import java.util.stream.Collectors;

public record StringArgument(String argument) implements Argument {

    // Android uses ICU. An unmatched closing brace, accepted by desktop Java,
    // produces U_REGEX_RULE_SYNTAX there. Quote both delimiters.
    private static final Pattern PLACEHOLDER = Pattern.compile("\\$\\{(.*?)\\}");

    @Override
    public List<String> toString(Map<String, String> keys, Map<String, Boolean> features) {
        String res = argument;
        Matcher m = PLACEHOLDER.matcher(argument);
        while (m.find()) {
            String entry = m.group();
            res = res.replace(entry, keys.getOrDefault(entry, entry));
        }
        return Collections.singletonList(res);
    }
}
