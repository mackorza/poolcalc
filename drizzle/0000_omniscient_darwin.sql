CREATE TABLE "matches" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"tournament_id" uuid NOT NULL,
	"round_number" integer NOT NULL,
	"table_number" integer NOT NULL,
	"team1_id" uuid NOT NULL,
	"team2_id" uuid NOT NULL,
	"winner_id" uuid,
	"completed_at" timestamp with time zone,
	"stage" text DEFAULT 'pool' NOT NULL,
	"bracket_position" integer,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "round_number_positive" CHECK ("matches"."round_number" > 0),
	CONSTRAINT "table_number_positive" CHECK ("matches"."table_number" > 0),
	CONSTRAINT "different_teams" CHECK ("matches"."team1_id" != "matches"."team2_id"),
	CONSTRAINT "winner_must_be_participant" CHECK ("matches"."winner_id" IS NULL OR "matches"."winner_id" = "matches"."team1_id" OR "matches"."winner_id" = "matches"."team2_id")
);
--> statement-breakpoint
CREATE TABLE "teams" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"tournament_id" uuid NOT NULL,
	"player1_name" text NOT NULL,
	"player2_name" text NOT NULL,
	"points" integer DEFAULT 0 NOT NULL,
	"wins" integer DEFAULT 0 NOT NULL,
	"losses" integer DEFAULT 0 NOT NULL,
	"pool_group" text,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "tournaments" (
	"id" uuid PRIMARY KEY DEFAULT gen_random_uuid() NOT NULL,
	"venue_name" text NOT NULL,
	"venue_location" text,
	"tournament_date" date NOT NULL,
	"start_time" time,
	"num_tables" integer NOT NULL,
	"num_rounds" integer NOT NULL,
	"num_players" integer DEFAULT 0 NOT NULL,
	"status" text DEFAULT 'setup' NOT NULL,
	"tournament_format" text DEFAULT 'round_robin' NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "num_tables_positive" CHECK ("tournaments"."num_tables" > 0),
	CONSTRAINT "num_rounds_positive" CHECK ("tournaments"."num_rounds" > 0)
);
--> statement-breakpoint
ALTER TABLE "matches" ADD CONSTRAINT "matches_tournament_id_tournaments_id_fk" FOREIGN KEY ("tournament_id") REFERENCES "public"."tournaments"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "matches" ADD CONSTRAINT "matches_team1_id_teams_id_fk" FOREIGN KEY ("team1_id") REFERENCES "public"."teams"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "matches" ADD CONSTRAINT "matches_team2_id_teams_id_fk" FOREIGN KEY ("team2_id") REFERENCES "public"."teams"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "matches" ADD CONSTRAINT "matches_winner_id_teams_id_fk" FOREIGN KEY ("winner_id") REFERENCES "public"."teams"("id") ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "teams" ADD CONSTRAINT "teams_tournament_id_tournaments_id_fk" FOREIGN KEY ("tournament_id") REFERENCES "public"."tournaments"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "idx_matches_tournament" ON "matches" USING btree ("tournament_id");--> statement-breakpoint
CREATE INDEX "idx_matches_round" ON "matches" USING btree ("tournament_id","round_number");--> statement-breakpoint
CREATE INDEX "idx_matches_completed" ON "matches" USING btree ("tournament_id","completed_at");--> statement-breakpoint
CREATE INDEX "idx_matches_stage" ON "matches" USING btree ("tournament_id","stage");--> statement-breakpoint
CREATE INDEX "idx_teams_tournament" ON "teams" USING btree ("tournament_id");--> statement-breakpoint
CREATE INDEX "idx_teams_points" ON "teams" USING btree ("tournament_id","points");