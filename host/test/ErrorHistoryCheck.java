package win.cheems.independent;

import java.nio.file.*;

public final class ErrorHistoryCheck {
    public static void main(String[] args) throws Exception {
        Path storage = Files.createTempDirectory("history-test");
        ErrorHistory history = new ErrorHistory(storage.toFile());
        assert history.read().isEmpty();
        history.save(1, "");
        assert history.read().isEmpty();
        history.save(2, "第一次");
        history.save(2, "更新后的记录\nAndroid API 37");
        var reopened = new ErrorHistory(storage.toFile()).read();
        assert reopened.size() == 1;
        assert reopened.get(0).get("summary").equals("更新后的记录\nAndroid API 37");
        for (long i = 3; i <= 27; i++) history.save(i, "错误 " + i);
        Thread.sleep(20);
        history.save(28, "最近一次");
        assert history.read().size() == 20;
        assert history.read().get(0).get("summary").equals("最近一次");
        Path dir = storage.resolve("game-errors");
        Files.write(dir.resolve("29.report"), new byte[]{1});
        Path unrelated = Files.createFile(dir.resolve("keep"));
        assert history.read().size() == 20;
        history.clear();
        assert history.read().isEmpty();
        history.save(30, "中".repeat(10000));
        assert history.read().get(0).get("summary").toString().length() == 8192;
        history.clear();
        Files.delete(unrelated);
        Files.delete(dir);
        Files.delete(storage);
        System.out.println("ErrorHistory checks passed");
    }
}
