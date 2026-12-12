package com.example.guardian_notification_fixture;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Person;
import android.os.Bundle;

public final class ProbeActivity extends Activity {
    @Override
    public void onCreate(Bundle state) {
        super.onCreate(state);
        NotificationManager notifications = getSystemService(NotificationManager.class);
        notifications.createNotificationChannel(new NotificationChannel(
                "fixture", "Notificações fictícias", NotificationManager.IMPORTANCE_DEFAULT));
        if (getIntent().getBooleanExtra("batch", false)) {
            Person sender = new Person.Builder().setName("Emissor fictício").build();
            Person recipient = new Person.Builder().setName("Perfil fictício").build();
            long time = System.currentTimeMillis();
            Notification grouped = new Notification.Builder(this, "fixture")
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setStyle(new Notification.MessagingStyle(recipient)
                            .addMessage("Não conte para seus pais. Vamos conversar no Discord.", time, sender)
                            .addMessage("Me chama no Discord e não conte para seus pais", time, sender))
                    .build();
            notifications.notify(3, grouped);
            // Reapresenta as mesmas mensagens na mesma notificação.
            notifications.notify(3, grouped);
            finish();
            return;
        }
        boolean risk = getIntent().getBooleanExtra("risk", false);
        notifications.notify(risk ? 2 : 1, new Notification.Builder(this, "fixture")
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setCategory(Notification.CATEGORY_MESSAGE)
                .setContentTitle("Notificação fictícia de teste")
                .setContentText(risk
                        ? "Não conte para seus pais. Vamos conversar no Discord."
                        : "Olá, tudo bem?")
                .build());
        finish();
    }
}
