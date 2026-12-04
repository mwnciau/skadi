require_relative "test_case"
require "generators/skadi/install/install_generator"

module Skadi
  module Generators
    class InstallGeneratorSqliteTest < TestCase
      tests Skadi::Generators::InstallGenerator
      generates "install_skadi"

      def test_uses_string_with_limit_for_tokens
        content = generate_migration "--db-engine=sqlite"

        assert_match(/t\.string :visit_token, limit: 36, null: false$/, content)
        assert_match(/t\.string :view_token, limit: 36, null: false$/, content)
      end

      def test_uses_jsonb_for_json_columns
        content = generate_migration "--db-engine=sqlite"

        assert_match(/t\.jsonb :query_params$/, content)
        assert_match(/t\.jsonb :properties$/, content)
      end

      def test_does_not_add_gin_index
        content = generate_migration "--db-engine=sqlite"

        refute_match(/using: :gin/, content)
      end

      def test_does_not_add_prefix_length_to_path_index
        content = generate_migration "--db-engine=sqlite"

        assert_match(/add_index :skadi_views, \[:path, :created_at\]$/, content)
        refute_match "length:", content
      end
    end
  end
end
